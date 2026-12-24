#!/bin/sh
# Runs every step of the example from an empty state and removes everything at the end.
# KEEP=1 ./run.sh leaves the containers running for a closer look.
set -eu
cd "$(dirname "$0")"

fail=0
say()  { printf '\n== %s\n' "$*"; }
dc()   { docker compose "$@"; }
up()   { dc up -d "$@" >/dev/null 2>&1 || { dc up -d "$@"; exit 1; }; }
cleanup() { [ -n "${KEEP:-}" ] || dc down -v --remove-orphans >/dev/null 2>&1; }
trap cleanup EXIT

# All requests go through curl inside a container, so no port is published.
put()  { printf '%s' "$3" | dc exec -T "$1" sh -c "cat >/tmp/f && curl -sf -T /tmp/f http://$1:8888/buckets/$2 >/dev/null"; }
get()  { dc exec -T "$1" curl -s "http://$1:8888/buckets/$2"; }
del()  { dc exec -T "$1" curl -s -X DELETE "http://$1:8888/buckets/$2"; }
code() { dc exec -T "$1" curl -s -o /dev/null -w '%{http_code}' "http://$1:8888/buckets/$2" || true; }
shell() { s=$1; shift; echo "$*" | dc exec -T "$s" weed shell -master="$s:9333" 2>/dev/null; }

until_() { # until_ <seconds> <command...>
  n=$1; shift
  while ! "$@" >/dev/null 2>&1; do n=$((n - 1)); [ "$n" -gt 0 ] || return 1; sleep 1; done
}
is()    { [ "$(code "$1" "$2")" = "$3" ]; }
check() { d=$1; shift; if "$@"; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi; }
ready() { until_ 60 put "$1" "probe/$1" up; }
verify() { dc exec -T a weed filer.sync.verify -a=a:8888 -a.path=/buckets -b=b:8888 -b.path=/buckets 2>&1; }

cleanup
say "1. one way, a -> b, and b has some old history of its own"
SYNC_ARGS=-isActivePassive; export SYNC_ARGS
up a b
ready a; ready b; del b probe/b
for i in 1 2 3 4 5; do put a "docs/$i.txt" "file $i"; done
put b docs/1.txt "old test on b"; del b docs/1.txt          # history on b, before the sync
up sync
check "a's files reach b" until_ 60 is b docs/5.txt 200
check "and docs/1.txt too" until_ 30 is b docs/1.txt 200

say "2. a delete is copied as well: a standby is not a backup"
del a docs/2.txt
check "deleted on a, gone on b" until_ 30 is b docs/2.txt 404

say "3. what the sync leaves behind: everything outside /buckets"
shell a "s3.configure -user=zlab-app -access_key=zlabfakekey -secret_key=zlab-fake-secret -buckets=docs -actions=Read,Write,List -apply" >/dev/null
shell a "fs.configure -locationPrefix=/buckets/docs/tmp/ -ttl=1d -apply" >/dev/null
sleep 10
for s in a b; do
  printf '%s: S3 identity %s, path rule %s\n' "$s" \
    "$(shell $s 's3.configure' | grep -c zlab-app || true)" \
    "$(shell $s 'fs.configure' | grep -c docs/tmp || true)"
done

say "4. from one way to both ways, with a start time for b -> a"
start="-b.fromTsMs=$(date +%s)000"
[ -z "${NOSEED:-}" ] || start=""                              # NOSEED=1: see what goes wrong
export SYNC_ARGS=$start; up sync
put b docs/seed.txt "first write on b"
check "written on b, reaches a" until_ 60 is a docs/seed.txt 200
sleep 10
echo "docs/1.txt on a: $(code a docs/1.txt)"
[ -z "${NOSEED:-}" ] || exit 0
echo "waiting for the position to be saved (written once a minute)"; sleep 65
export SYNC_ARGS=; up sync                      # without the start time again

say "5. a is killed while the sync is behind, b takes over"
dc stop sync >/dev/null 2>&1                                  # stands in for a sync that lags
put a docs/late.txt "last write on a"
dc kill a >/dev/null 2>&1                                     # a crash, not a clean stop
export SYNC_ARGS=; up --no-deps sync                          # keeps retrying until a is back
echo "the last write, read from b: $(code b docs/late.txt)"
put b docs/6.txt "written during the outage"
del b docs/3.txt

say "6. a returns: wait for the sync before going back"
dc start a >/dev/null 2>&1; until_ 60 is a docs/5.txt 200
echo "a answers again, docs/6.txt on a: $(code a docs/6.txt)"
check "b's new file reaches a" until_ 90 is a docs/6.txt 200
check "b's delete reaches a"   until_ 60 is a docs/3.txt 404

say "7. compare both sides"
echo "docs/late.txt on a: $(code a docs/late.txt), on b: $(code b docs/late.txt)"
verify | grep -E 'MISSING|MISMATCH|ONLY_IN|Total' || true
echo "write the missing file once more on a, then compare again"
put a docs/late.txt "$(get a docs/late.txt)"
check "a's last write reaches b" until_ 60 is b docs/late.txt 200
check "no difference left" until_ 30 verify
verify | grep -E 'Files verified|Total'

[ "$fail" = 0 ] && say "all checks passed" || { say "something failed"; exit 1; }

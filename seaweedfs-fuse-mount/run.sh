#!/bin/sh
# Runs every step of the example from an empty state and removes everything at the end.
# KEEP=1 ./run.sh leaves the containers running for a closer look.
set -eu
cd "$(dirname "$0")"

fail=0
say()   { printf '\n== %s\n' "$*"; }
dc()    { docker compose "$@"; }
on()    { s=$1; shift; dc exec -T "$s" sh -c "$*"; }
bg()    { s=$1; shift; dc exec -d "$s" sh -c "$*"; }
check() { d=$1; shift; if "$@"; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi; }
same()  { [ "$1" = "$2" ]; }
cleanup() { [ -n "${KEEP:-}" ] || dc down -v --remove-orphans -t 2 >/dev/null 2>&1; }
tmp=$(mktemp -d)
trap 'cleanup; rm -rf "$tmp"' EXIT

mount_on() { # mount_on <client> [extra options]
  on "$1" "mkdir -p /mnt/t; mountpoint -q /mnt/t && fusermount -u /mnt/t
    weed mount -filer=server:8888 -filer.path=/buckets/docs -dir=/mnt/t \
      -volumeServerAccess=filerProxy -cacheDir=/var/cache/weed ${2:-} >/tmp/mount.log 2>&1 &
    n=0; until mountpoint -q /mnt/t; do n=\$((n + 1)); [ \$n -lt 60 ] || exit 1; sleep 0.5; done"
}
race() { # both clients append 200 lines to the same file, starting in the same second
  on m1 "rm -f /mnt/t/log; : >/mnt/t/log"; sleep 1
  t=$(($(on m1 'cut -d. -f1 /proc/uptime') + 3))
  loop="while [ \$(cut -d. -f1 /proc/uptime) -lt $t ]; do sleep 0.01; done; bad=0
    for i in \$(seq 200); do echo line >>/mnt/t/log || bad=\$((bad + 1)); done 2>/dev/null; echo \$bad"
  on m1 "$loop" >"$tmp/1" & p1=$!; on m2 "$loop" >"$tmp/2" & p2=$!
  wait $p1 && wait $p2 || { echo "one of the two clients did not run"; exit 1; }
  sleep 1
  echo "400 lines appended, $(($(cat "$tmp/1") + $(cat "$tmp/2"))) reported an error, $(on m1 'wc -l </mnt/t/log') are in the file"
}

cleanup
dc up -d >/dev/null 2>&1 || { dc up -d; exit 1; }
n=0; until on server "curl -sf http://server:8888/ >/dev/null && echo x | curl -sf -T - http://server:8888/buckets/docs/hello >/dev/null"; do
  n=$((n + 1)); [ $n -lt 60 ] || exit 1; sleep 1
done
mount_on m1; mount_on m2

say "1. one file, three ways to read it"
on m1 "echo 'from m1' >/mnt/t/a.txt"; sleep 1
check "second mount" same "$(on m2 'cat /mnt/t/a.txt')" "from m1"
check "filer HTTP"   same "$(on server 'curl -s http://server:8888/buckets/docs/a.txt')" "from m1"
echo "a file written over HTTP, seen in the mount: $(on m1 'ls -ln /mnt/t/hello')"

say "2. a file that is still open is incomplete elsewhere"
bg m1 "exec 3>/mnt/t/open.txt; printf 'first ' >&3; sleep 6; printf second >&3"
sleep 3; echo "while open:  '$(on m2 'cat /mnt/t/open.txt')'"
sleep 5; echo "after close: '$(on m2 'cat /mnt/t/open.txt')'"

say "3. two mounts, the same file, no coordination (the default)"
race
bg m1 "flock /mnt/t/lock sleep 5"; sleep 1
on m2 "flock -n /mnt/t/lock echo 'flock: m2 gets the lock that m1 holds' || echo 'flock: m2 is refused'"

say "4. the same with -dlm on both mounts"
sleep 5; mount_on m1 -dlm; mount_on m2 -dlm
race
bg m1 "flock /mnt/t/lock sleep 5"; sleep 1
on m2 "flock -n /mnt/t/lock echo 'flock: m2 gets the lock that m1 holds' || echo 'flock: m2 is refused'"
sleep 5

say "5. the server goes away: operations hang first, some fail later"
dc kill server >/dev/null 2>&1
for cmd in "cat /mnt/t/a.txt" "ls /mnt/t" "touch /mnt/t/new"; do
  rc=0; on m1 "timeout -s KILL 8 $cmd >/dev/null 2>&1" 2>/dev/null || rc=$?
  check "'$cmd' still waiting after 8 s" same "$rc" 137
done
for k in 1 2 3 4; do bg m1 "echo $k >/mnt/t/wait$k; echo \$? >/tmp/wait$k"; done
sleep 5; dc start server >/dev/null 2>&1; t0=$(date +%s)
n=0; until on m1 'test -s /tmp/wait1 && test -s /tmp/wait2 && test -s /tmp/wait3 && test -s /tmp/wait4'; do
  n=$((n + 1)); [ $n -lt 120 ] || break; sleep 1
done
echo "4 new files written during the outage, all settled $(($(date +%s) - t0)) s after the restart"
for k in 1 2 3 4; do
  if [ "$(on m1 "cat /tmp/wait$k")" = 0 ]; then
    check "write $k waited and succeeded, its content is there" same "$(on m2 "cat /mnt/t/wait$k")" "$k"
  else
    echo "note  write $k returned an error to the application"
  fi
done

say "6. the mount process dies, and the application writes into the empty directory"
on m1 'pkill -9 weed; sleep 1; ls /mnt/t 2>&1 || true
  fusermount -uz /mnt/t; echo stray >/mnt/t/stray.txt; echo "write without the mount: rc=$?"'
mount_on m1
check "after mounting again, stray.txt is nowhere to be seen" on m1 '! test -e /mnt/t/stray.txt'
on m1 'fusermount -u /mnt/t; rm /mnt/t/stray.txt; chmod 0555 /mnt/t
  adduser -D app; su app -c "echo stray >/mnt/t/stray.txt" 2>&1 || true'
check "with a read-only mount point the write fails" on m1 '! test -e /mnt/t/stray.txt'
mount_on m1
check "and the mount itself still works on top of it" on m1 'test -e /mnt/t/a.txt'

[ "$fail" = 0 ] && say "all checks passed" || { say "something failed"; exit 1; }

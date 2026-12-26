#!/bin/bash
# Two imports of the same transaction, both past the "does it exist" check. Needs only Docker.
set -euo pipefail
name=review-duplicate-import-$$
tmp=$(mktemp -d)
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true; rm -r "$tmp"' EXIT
docker run -d --name "$name" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine >/dev/null
pg() { docker exec -i "$name" psql -h 127.0.0.1 -U postgres -qtA -v ON_ERROR_STOP=1 "$@" 2>&1; }
for _ in $(seq 60); do echo 'SELECT 1' | pg >/dev/null 2>&1 && break; sleep 1; done

reset() { # with or without a unique constraint
  { echo 'SET client_min_messages = warning; DROP TABLE IF EXISTS ledger;'
    echo "CREATE TABLE ledger (source text, transaction_id int, amount int${1:+, UNIQUE (source, transaction_id)});"; } | pg; }

# File A holds transaction 42. File B holds 42 as well, and nine others.
a='(42, 100)'
b='(42, 100),(43, 100),(44, 100),(45, 100),(46, 100),(47, 100),(48, 100),(49, 100),(50, 100),(51, 100)'

# The import: look up what is missing, wait at the gate, write it, report the number of rows added.
import() { # rows, extra clause
  echo "BEGIN;
CREATE TEMP TABLE f (transaction_id int, amount int) ON COMMIT DROP;
INSERT INTO f VALUES $1;
CREATE TEMP TABLE missing ON COMMIT DROP AS SELECT f.* FROM f
  WHERE NOT EXISTS (SELECT 1 FROM ledger l WHERE l.source = 'bank' AND l.transaction_id = f.transaction_id);
SELECT pg_advisory_xact_lock_shared(1) \\g /dev/null
WITH w AS (INSERT INTO ledger SELECT 'bank', transaction_id, amount FROM missing ORDER BY 1, 2 $2 RETURNING 1)
SELECT count(*) FROM w;
COMMIT;"; }

waiting() { echo "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND NOT granted" | pg; }
# The gate keeps every import between its lookup and its write until we open it.
shut_gate() {
  { echo 'SELECT pg_advisory_lock(1) \g /dev/null'; while [ ! -e "$tmp/open" ]; do sleep 0.1; done; } | pg >"$tmp/gate" & gate=$!
  until [ "$(echo "SELECT count(*) FROM pg_locks WHERE locktype = 'advisory' AND granted" | pg)" = 1 ]; do sleep 0.1; done; }
open_gate() { # once this many imports are waiting
  local n=0
  until [ "$(waiting)" = "$1" ]; do
    n=$((n + 1)); [ $n -lt 100 ] || { echo 'the imports never reached the gate'; cat "$tmp/a" "$tmp/b"; touch "$tmp/open"; exit 1; } >&2; sleep 0.1; done
  touch "$tmp/open"; wait "$gate"; rm "$tmp/open"; }
together() { # rows of A, rows of B, extra clause
  shut_gate
  import "$1" "$3" | pg >"$tmp/a" & local pa=$!
  import "$2" "$3" | pg >"$tmp/b" & local pb=$!
  open_gate 2; ended $pa "$tmp/a"; ended $pb "$tmp/b"; }
ended() { # an import may only fail because of the constraint
  wait "$1" || grep -q 'duplicate key' "$2" || { echo 'an import failed:'; cat "$2"; exit 1; } >&2; }

row() { printf '  %-42s%s\n' "$1" "$2"; }
of42() { echo 'SELECT count(*) FROM ledger WHERE transaction_id = 42' | pg; }
others() { echo 'SELECT count(*) FROM ledger WHERE transaction_id <> 42' | pg; }
result() { row 'transaction 42 is in the ledger' "$(of42) x"; row 'the other nine that were saved' "$(others)"; }
check() { [ "$1" = "$2" ] || { echo "expected $2, got $1" >&2; exit 1; }; }

echo '== the test the author ran: file B twice, one after the other'
reset; one=$(import "$b" '' | pg); two=$(import "$b" '' | pg)
row 'rows added' "$one, then $two"; result; check "$one,$two,$(of42)" 10,0,1

echo '== files A and B at the same time, no constraint'
reset; together "$a" "$b" ''; result; check "$(of42),$(others)" 2,9

# With plain inserts, whoever writes second fails. A does not stop at the gate, so B is always second.
echo '== a unique constraint, B arrives second'
reset unique; : >"$tmp/a"; shut_gate
import "$b" '' | pg >"$tmp/b" & pb=$!
until [ "$(waiting)" = 1 ]; do sleep 0.1; done
import "$a" '' | grep -v advisory | pg >"$tmp/a"
open_gate 1; ended $pb "$tmp/b"
grep -q 'duplicate key' "$tmp/b" || { echo 'B was expected to fail'; cat "$tmp/b"; exit 1; } >&2
row 'B is told' 'duplicate key value'; result; check "$(of42),$(others)" 1,0

echo '== a unique constraint and ON CONFLICT DO NOTHING'
reset unique; together "$a" "$b" 'ON CONFLICT DO NOTHING'; result; check "$(of42),$(others)" 1,9

echo '== the same, but B says transaction 42 is 900, not 100'
reset unique; import "$a" 'ON CONFLICT DO NOTHING' | pg >/dev/null
n=$(import "${b/(42, 100)/(42, 900)}" 'ON CONFLICT DO NOTHING' | pg)
amount=$(echo 'SELECT amount FROM ledger WHERE transaction_id = 42' | pg)
row 'B is told' "$n rows added"; row 'amount of transaction 42' "$amount"; check "$n,$amount" 9,100

#!/bin/bash
# A small ALTER TABLE that stops everybody. Needs only Docker.
set -euo pipefail
name=alter-demo-$$
tmp=$(mktemp -d)
trap 'docker rm -fv "$name" "$name-pg" >/dev/null 2>&1 || true; rm -r "$tmp"' EXIT
docker run -d --name "$name" -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -e MYSQL_DATABASE=shop mysql:8.4 >/dev/null
docker run -d --name "$name-pg" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine >/dev/null
my() { docker exec -i "$name" mysql -h127.0.0.1 -uroot -N shop 2>&1; }
pg() { docker exec -i "$name-pg" psql -h 127.0.0.1 -U postgres -qtA 2>&1; }
until echo 'SELECT 1' | my >/dev/null 2>&1; do sleep 0.5; done
until echo 'SELECT 1' | pg >/dev/null 2>&1; do sleep 0.5; done
row() { printf '%-52s%s\n' "$1" "$2"; }
# "works" needs proof: the last statement of the session prints END. No error message alone could also mean that it never ran.
result() { # label, expected (works or timeout), output of the session
  local got; got=$(grep -m1 ERROR "$3" | sed -E 's/ at line [0-9]+//; s/;.*//' || true)
  if [ -z "$got" ] && [ "$(tail -1 "$3")" = END ]; then got=works; fi
  row "$1" "${got:-did not finish: $(tail -1 "$3")}"
  case "$2 $got" in 'works works' | 'timeout '*'Lock wait timeout'* | 'timeout '*'due to lock timeout'*) ;; *) echo "expected: $2"; exit 1;; esac
}
schema='CREATE TABLE orders (id INT PRIMARY KEY, note VARCHAR(20)); INSERT INTO orders VALUES (1, NULL), (2, NULL);'
echo "$schema" | my; echo "$schema" | pg

row 'MySQL, lock_wait_timeout by default' "$(echo 'SELECT @@global.lock_wait_timeout' | my) s"
row 'PostgreSQL, lock_timeout by default' "$(echo 'SHOW lock_timeout' | pg)"

# 1. somebody reads and leaves the transaction open for 6 s  2. ALTER after 1 s  3. a new reader after 2 s, waits at most 2 s
scene() { # db, first, alter, reader
  { echo "$2"; sleep 6; } | $1 > "$tmp/1" & first=$!
  (sleep 1; echo "$3 SELECT 'END';" | $1 > "$tmp/2") & (sleep 2; echo "$4 SELECT 'END';" | $1 > "$tmp/3") &
}
finish() { # the other two may end with an error, that is what we want to see
  wait $first && ! grep -q ERROR "$tmp/1" || { echo 'the first session failed'; cat "$tmp/1"; exit 1; }
  wait
}
idle='START TRANSACTION; SELECT * FROM orders;'
read_my='SET lock_wait_timeout = 2; SELECT note FROM orders WHERE id = 2;'
read_pg="SET lock_timeout = '2s'; SELECT note FROM orders WHERE id = 2;"

echo '== an open transaction has read the table, then ALTER TABLE, then a new SELECT'
scene my "$idle" 'ALTER TABLE orders ADD a INT, ALGORITHM=INSTANT;' "$read_my"
sleep 3
echo "SELECT CONCAT_WS(' | ', COMMAND, NULLIF(STATE, ''), INFO) FROM information_schema.processlist WHERE DB = 'shop' AND ID <> CONNECTION_ID() ORDER BY TIME DESC, ID" | my > "$tmp/list"
echo "SELECT CONCAT_WS(' | ', p.COMMAND, h.SQL_TEXT) FROM sys.schema_table_lock_waits w JOIN performance_schema.processlist p ON p.ID = w.blocking_pid
  JOIN performance_schema.threads t ON t.PROCESSLIST_ID = p.ID JOIN performance_schema.events_statements_history h ON h.THREAD_ID = t.THREAD_ID
  WHERE w.blocking_lock_type = 'SHARED_READ' ORDER BY h.SQL_TEXT LIKE 'SELECT * %' DESC LIMIT 1" | my > "$tmp/waits"; finish
result 'MySQL: the SELECT' timeout "$tmp/3"
scene pg "$idle" 'ALTER TABLE orders ADD a INT;' "$read_pg"; finish
result 'PostgreSQL: the SELECT' timeout "$tmp/3"
echo '== the same, ALTER TABLE gives up after 1 s'
scene my "$idle" 'SET lock_wait_timeout = 1; ALTER TABLE orders ADD b INT, ALGORITHM=INSTANT;' "SELECT SLEEP(1); $read_my"; finish
result 'MySQL: ALTER TABLE' timeout "$tmp/2"; result 'MySQL: the SELECT' works "$tmp/3"
scene pg "$idle" "SET lock_timeout = '1s'; ALTER TABLE orders ADD b INT;" "SELECT pg_sleep(1); $read_pg"; finish
result 'PostgreSQL: ALTER TABLE' timeout "$tmp/2"; result 'PostgreSQL: the SELECT' works "$tmp/3"
echo '== the first one reads without a transaction'
scene my 'SELECT * FROM orders;' 'SET lock_wait_timeout = 1; ALTER TABLE orders ADD c INT, ALGORITHM=INSTANT;' "$read_my"; finish
result 'MySQL: ALTER TABLE' works "$tmp/2"
echo '== what MySQL shows while everybody waits'
cat "$tmp/list"; [ "$(grep -c 'Waiting for table metadata lock' "$tmp/list")" = 2 ]
echo '== the connection that holds the lock, and what it ran'
cat "$tmp/waits"; [ -s "$tmp/waits" ]

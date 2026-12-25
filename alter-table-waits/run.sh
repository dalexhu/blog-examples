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
short() { grep -m1 ERROR "$1" | sed -E 's/ at line [0-9]+//; s/;.*//' || echo works; }
schema='CREATE TABLE orders (id INT PRIMARY KEY, note VARCHAR(20)); INSERT INTO orders VALUES (1, NULL), (2, NULL);'
echo "$schema" | my; echo "$schema" | pg

row 'MySQL, lock_wait_timeout by default' "$(echo 'SELECT @@global.lock_wait_timeout' | my) s"
row 'PostgreSQL, lock_timeout by default' "$(echo 'SHOW lock_timeout' | pg)"

# 1. somebody reads and leaves the transaction open for 6 s  2. ALTER after 1 s  3. a new reader after 2 s, waits at most 2 s
scene() { # db, first, alter, reader
  { echo "$2"; sleep 6; } | $1 > "$tmp/1" & (sleep 1; echo "$3" | $1 > "$tmp/2") & (sleep 2; echo "$4" | $1 > "$tmp/3") &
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
  WHERE w.blocking_lock_type = 'SHARED_READ' ORDER BY h.SQL_TEXT LIKE 'SELECT * %' DESC LIMIT 1" | my > "$tmp/waits"; wait
row 'MySQL: the SELECT' "$(short "$tmp/3")"
scene pg "$idle" 'ALTER TABLE orders ADD a INT;' "$read_pg"; wait
row 'PostgreSQL: the SELECT' "$(short "$tmp/3")"
echo '== the same, ALTER TABLE gives up after 1 s'
scene my "$idle" 'SET lock_wait_timeout = 1; ALTER TABLE orders ADD b INT, ALGORITHM=INSTANT;' "SELECT SLEEP(1); $read_my"; wait
row 'MySQL: ALTER TABLE' "$(short "$tmp/2")"; row 'MySQL: the SELECT' "$(short "$tmp/3")"
scene pg "$idle" "SET lock_timeout = '1s'; ALTER TABLE orders ADD b INT;" "SELECT pg_sleep(1); $read_pg"; wait
row 'PostgreSQL: ALTER TABLE' "$(short "$tmp/2")"; row 'PostgreSQL: the SELECT' "$(short "$tmp/3")"
echo '== the first one reads without a transaction'
scene my 'SELECT * FROM orders;' 'SET lock_wait_timeout = 1; ALTER TABLE orders ADD c INT, ALGORITHM=INSTANT;' "$read_my"; wait
row 'MySQL: ALTER TABLE' "$(short "$tmp/2")"
echo '== what MySQL shows while everybody waits'
cat "$tmp/list"
echo '== the connection that holds the lock, and what it ran'
cat "$tmp/waits"

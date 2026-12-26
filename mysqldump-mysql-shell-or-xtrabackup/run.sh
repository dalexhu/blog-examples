#!/usr/bin/env bash
# Compare mysqldump, MySQL Shell and Percona XtraBackup on one made-up data set.
# Usage: ./run.sh all            everything, one round, then clean up
#        ./run.sh up | data | bench <round> | table | ddl | incremental | pitr | summary | down
set -euo pipefail
cd "$(dirname "$0")"

P=${PREFIX:-zlab-bak}
MYSQL_IMAGE=${MYSQL_IMAGE:-mysql:8.4.10}
PXB_IMAGE=${PXB_IMAGE:-percona/percona-xtrabackup:8.4.0-8.1}
PW=example-only-password
THREADS=${THREADS:-4}
CPUS=${CPUS:-4}
RESULTS=${RESULTS:-$PWD/results.tsv}
MB=/backup   # the backup volume, seen by every container

src()  { docker exec -i -e MYSQL_PWD=$PW "$P-src" bash -c "$1"; }
dst()  { docker exec -i -e MYSQL_PWD=$PW "$P-dst" bash -c "$1"; }
pxb()  { docker exec -i -e MYSQL_PWD=$PW "$P-pxb" bash -c "$1"; }
q()    { docker exec -i -e MYSQL_PWD=$PW "$P-$1" mysql -h127.0.0.1 -uroot -N -B -e "$2"; }
shell_js() { # container, JavaScript
  docker exec -i "$P-$1" mysqlsh --log-level=none --js "root:$PW@127.0.0.1:3306" -e "$2" 2>&1 |
    grep -vE 'LC_ALL|Using a password' || true
}
now()  { docker exec "$P-pxb" bash -c 'echo $EPOCHREALTIME'; }
# timed <label> <command...>: append "label <tab> seconds" to the results
timed() {
  local label=$1 a b; shift
  a=$(now); "$@" > "/tmp/$P.log" 2>&1 || { echo "FAILED: $label"; tail -20 "/tmp/$P.log"; return 1; }
  b=$(now)
  awk -v l="$label" -v a="$a" -v b="$b" 'BEGIN{printf "%s\t%.2f\n", l, b-a}' | tee -a "$RESULTS"
}
size() { printf 'size: %s\t%s\n' "$1" "$(pxb "du -sm --apparent-size $2 | cut -f1")" | tee -a "$RESULTS"; }
wait_up() {
  for _ in $(seq 240); do
    docker exec -e MYSQL_PWD=$PW "$P-$1" mysqladmin -h127.0.0.1 -uroot ping >/dev/null 2>&1 && return
    sleep 0.25
  done
  echo "$P-$1 did not start"; docker logs --tail 20 "$P-$1"; return 1
}

server() { # name, server id
  docker run -d --name "$P-$1" --network "$P-net" --cpus "$CPUS" --memory 4g \
    -e MYSQL_ROOT_PASSWORD=$PW -v "$P-$1:/var/lib/mysql" -v "$P-backup:$MB" "$MYSQL_IMAGE" \
    --server-id="$2" --gtid-mode=ON --enforce-gtid-consistency=ON --local-infile=ON \
    --innodb-buffer-pool-size=1G --innodb-redo-log-capacity=1G >/dev/null
}

up() {
  docker network create "$P-net" >/dev/null
  server src 1; server dst 2
  docker run -d --name "$P-pxb" --network "$P-net" --cpus "$CPUS" --user root --entrypoint sleep \
    -v "$P-src:/var/lib/mysql" -v "$P-dst:/dst" -v "$P-backup:$MB" "$PXB_IMAGE" infinity >/dev/null
  wait_up src; wait_up dst
  pxb "chmod 777 $MB"
  echo "up: $MYSQL_IMAGE, $PXB_IMAGE, $CPUS CPUs per container, $THREADS threads"
}

data() { # two large tables, one small, deterministic content
  docker exec -i -e MYSQL_PWD=$PW "$P-src" mysql -h127.0.0.1 -uroot <<'SQL'
SET sql_log_bin = 0;
CREATE DATABASE shop;
USE shop;
CREATE TABLE seq (n INT PRIMARY KEY);
SET cte_max_recursion_depth = 1000;
INSERT INTO seq WITH RECURSIVE s(n) AS (SELECT 0 UNION ALL SELECT n+1 FROM s WHERE n < 999) SELECT n FROM s;
CREATE TABLE customers (
  id INT PRIMARY KEY, name VARCHAR(60) NOT NULL, email VARCHAR(80) NOT NULL, UNIQUE KEY (email));
CREATE TABLE events (
  id BIGINT PRIMARY KEY, order_id INT NOT NULL, kind VARCHAR(20) NOT NULL, note VARCHAR(255) NOT NULL,
  created DATETIME NOT NULL, KEY (order_id), KEY (kind, created));
CREATE TABLE orders (
  id INT PRIMARY KEY, customer_id INT NOT NULL, status VARCHAR(12) NOT NULL, amount DECIMAL(10,2) NOT NULL,
  ref CHAR(16) NOT NULL, created DATETIME NOT NULL,
  KEY (customer_id, created), KEY (status, created), KEY (ref));
INSERT INTO customers SELECT a.n*1000+b.n, CONCAT('Customer ', a.n*1000+b.n), CONCAT('c', a.n*1000+b.n, '@example.com')
  FROM seq a, seq b WHERE a.n < 100;
SQL
  local i pid pids=() rows
  for i in 0 1 2 3; do   # four sessions, each its own id range
    docker exec -i -e MYSQL_PWD=$PW "$P-src" mysql -h127.0.0.1 -uroot shop <<SQL &
SET sql_log_bin = 0;
INSERT INTO orders SELECT id, CRC32(id) % 100000, ELT(1 + CRC32(id+7) % 4, 'new','paid','shipped','closed'),
    (CRC32(id+13) % 100000)/100, LEFT(MD5(id),16), '2025-01-01' + INTERVAL (CRC32(id+3) % 31000000) SECOND
  FROM (SELECT ($i*500+a.n)*1000+b.n AS id FROM seq a, seq b WHERE a.n < 500) t;
INSERT INTO events SELECT id, CRC32(id) % 2000000, ELT(1 + CRC32(id+5) % 5, 'created','payment','packed','mail','note'),
    CONCAT('order event for customer ', CRC32(id+1) % 100000, ' ref ', MD5(id), ' ', REPEAT('processed by worker ', 1 + CRC32(id) % 6)),
    '2025-01-01' + INTERVAL (CRC32(id+9) % 31000000) SECOND
  FROM (SELECT ($i*500+a.n)*1000+b.n AS id FROM seq a, seq b WHERE a.n < 500) t;
SQL
    pids+=($!)
  done
  for pid in "${pids[@]}"; do wait "$pid" || { echo "loading the data failed"; return 1; }; done
  q src "SET sql_log_bin=0; DROP TABLE shop.seq; ANALYZE TABLE shop.orders, shop.events, shop.customers;" >/dev/null
  q src "CREATE USER 'app'@'%' IDENTIFIED BY 'example-only-app'; GRANT SELECT, INSERT ON shop.* TO 'app'@'%';"
  rows=$(q src "SELECT 'rows', (SELECT COUNT(*) FROM shop.orders), (SELECT COUNT(*) FROM shop.events), (SELECT COUNT(*) FROM shop.customers)")
  echo "$rows"
  [ "$rows" = $'rows\t2000000\t2000000\t100000' ] || { echo "the data is not complete, nothing is measured"; return 1; }
  q src "SELECT 'MB data, indexes', ROUND(SUM(data_length)/1048576), ROUND(SUM(index_length)/1048576) FROM information_schema.tables WHERE table_schema='shop'"
  size "source .ibd files" /var/lib/mysql/shop
}

sums() { q "$1" "CHECKSUM TABLE shop.customers, shop.events, shop.orders" | cut -f2 | paste -sd' ' -; }
same() { # compare the restored data with $EXPECT
  local got; got=$(sums dst)
  if [ "$got" = "$EXPECT" ]; then echo "  data identical"; else echo "  DATA DIFFERS: $got / $EXPECT"; return 1; fi
}
empty_dst() { q dst "DROP DATABASE IF EXISTS shop; RESET BINARY LOGS AND GTIDS"; }

# --- the three tools -------------------------------------------------------
dump_sql()    { src "mysqldump -h127.0.0.1 -uroot --single-transaction --routines --triggers --events --databases shop > $MB/$1.sql"; }
dump_sql_gz() { src "set -o pipefail; mysqldump -h127.0.0.1 -uroot --single-transaction --routines --triggers --events --databases shop | gzip > $MB/$1.sql.gz"; }
load_sql()    { dst "mysql -uroot -h127.0.0.1 < $MB/$1.sql"; }

dump_shell() { # name, threads, checksum
  shell_js src "util.dumpInstance('$MB/$1', {threads: $2, checksum: $3, showProgress: false})"
  src "test -f $MB/$1/@.done.json"      # the only proof that the dump finished
}
load_shell() { # name, threads, deferTableIndexes, checksum, more options
  shell_js dst "util.loadDump('$MB/$1', {threads: $2, deferTableIndexes: '$3', checksum: $4, skipBinlog: true,
    progressFile: '', showProgress: false${5:-, updateGtidSet: 'replace'}})"
}
dump_xb() { # name, more options
  pxb "xtrabackup --backup --host=$P-src --user=root --password=\$MYSQL_PWD --datadir=/var/lib/mysql --parallel=$THREADS --target-dir=$MB/$1 ${2:-}"
}
prepare_xb() { pxb "xtrabackup --prepare --use-memory=1G --target-dir=$MB/$1 ${2:-}"; }
clear_dst()  { docker stop "$P-dst" >/dev/null; pxb "find /dst -mindepth 1 -delete"; }
copy_xb()    { pxb "xtrabackup --copy-back --parallel=$THREADS --datadir=/dst --target-dir=$MB/$1 && chown -R 999:999 /dst"; }
start_dst()  { docker start "$P-dst" >/dev/null; wait_up dst; }

bench() {
  local r=${1:-1}
  echo "--- round $r"
  pxb "find $MB -mindepth 1 -delete"
  EXPECT=$(sums src)
  timed "backup: mysqldump"                    dump_sql d
  timed "backup: mysqldump | gzip"             dump_sql_gz d
  timed "backup: Shell, 1 thread"              dump_shell s1 1 false
  timed "backup: Shell, $THREADS threads"             dump_shell s4 "$THREADS" false
  timed "backup: Shell, $THREADS threads, checksum"   dump_shell sc "$THREADS" true
  timed "backup: XtraBackup"                   dump_xb x
  timed "backup: XtraBackup, zstd"             dump_xb xz "--compress=zstd --compress-threads=$THREADS"
  size "mysqldump" $MB/d.sql;  size "mysqldump | gzip" $MB/d.sql.gz
  size "Shell" $MB/s4;         size "XtraBackup" $MB/x;  size "XtraBackup, zstd" $MB/xz

  empty_dst; timed "restore: mysqldump" load_sql d; same
  empty_dst; timed "restore: Shell, 1 thread, indexes last" load_shell s4 1 all false; same
  empty_dst; timed "restore: Shell, $THREADS threads, default" load_shell s4 "$THREADS" fulltext false; same
  empty_dst; timed "restore: Shell, $THREADS threads, indexes last" load_shell s4 "$THREADS" all false; same
  empty_dst; timed "restore: Shell, $THREADS threads, indexes last, checksum" load_shell sc "$THREADS" all true; same
  timed "restore: XtraBackup, prepare" prepare_xb x
  clear_dst
  timed "restore: XtraBackup, copy back" copy_xb x
  timed "restore: XtraBackup, server start" start_dst; same
  timed "restore: XtraBackup zstd, decompress" pxb "xtrabackup --decompress --remove-original --parallel=$THREADS --target-dir=$MB/xz"
}

table() { # bring back one table, from the backups that "bench" left behind
  EXPECT=$(sums src)
  q dst "DROP TABLE shop.orders"
  timed "one table: mysqldump, cut out of the file" dst "sed -n '1,/^-- Current Database/p; /^USE /p; /^-- Table structure for table .orders./,/^-- Dumping events/p' $MB/d.sql | grep -v GTID_PURGED | mysql -h127.0.0.1 -uroot"
  same
  q dst "DROP TABLE shop.orders"
  timed "one table: Shell, includeTables" load_shell s4 "$THREADS" all false ", includeTables: ['shop.orders']"
  same
  q dst "SHOW CREATE TABLE shop.orders" | cut -f2 | sed 's/\\n/ /g' > "/tmp/$P.ddl"
  timed "one table: XtraBackup, prepare --export" prepare_xb xz --export
  q dst "DROP TABLE shop.orders"
  q dst "USE shop; $(cat "/tmp/$P.ddl"); ALTER TABLE orders DISCARD TABLESPACE"
  import_table() {
    pxb "cp $MB/xz/shop/orders.ibd $MB/xz/shop/orders.cfg /dst/shop/ && chown 999:999 /dst/shop/orders.*"
    q dst "ALTER TABLE shop.orders IMPORT TABLESPACE"
  }
  timed "one table: XtraBackup, copy and import" import_table
  same
}

ddl() { # an index is added online while each tool is working
  echo "--- mysqldump: reports success, but the dump does not match its GTID set"
  # The reader pauses, so mysqldump is still busy with an earlier table when the index appears.
  src "set -o pipefail; mysqldump -h127.0.0.1 -uroot --single-transaction --databases shop | { head -c 20000000; sleep 12; cat; } > $MB/ddl.sql; echo \"mysqldump exit codes: \${PIPESTATUS[*]}\"" &
  sleep 3
  q src "ALTER TABLE shop.orders ADD INDEX added_during_dump (amount), ALGORITHM=INPLACE, LOCK=NONE"
  echo "ADD INDEX finished while mysqldump was running"
  wait $!
  echo "index in the dump: $(src "grep -c added_during_dump $MB/ddl.sql")"
  empty_dst; load_sql ddl
  echo "replaying the binlog on top of it:"
  replay "$(q src 'SELECT @@gtid_executed')" 2>&1 | sed 's/^/  /' || true
  q src "ALTER TABLE shop.orders DROP INDEX added_during_dump"

  echo "--- MySQL Shell: DDL has to wait"
  (shell_js src "util.dumpInstance('$MB/ddl-shell', {threads: 2, maxRate: '20M', showProgress: false})" >/dev/null) &
  sleep 4; try_ddl; wait $!
  echo "--- XtraBackup: DDL has to wait, except with --lock-ddl=REDUCED"
  (dump_xb ddl-xb "--throttle=15" >/dev/null 2>&1) & sleep 4; try_ddl; wait $!
  (dump_xb ddl-xb2 "--throttle=15 --lock-ddl=REDUCED" >/dev/null 2>&1) & sleep 4; try_ddl; wait $!
  pxb "rm -rf $MB/ddl*"
}
try_ddl() {
  q src "INSERT INTO shop.customers VALUES (999999,'x','x'); DELETE FROM shop.customers WHERE id=999999" && echo "  writes: ok"
  q src "SET lock_wait_timeout=2; ALTER TABLE shop.customers ADD INDEX tmp_idx (name)" 2>&1 | sed 's/^/  ALTER: /' || true
  if [ "$(q src "SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema='shop' AND index_name='tmp_idx'")" != 0 ]; then
    echo "  ALTER: done during the backup"; q src "ALTER TABLE shop.customers DROP INDEX tmp_idx"
  fi
}

replay() { # apply every transaction in the given GTID set; the server skips those it already has
  pxb "ls /var/lib/mysql/binlog.0* | xargs mysqlbinlog --include-gtids='$(echo "$1" | tr -d '\n ' | sed 's/\\n//g')' | mysql -h$P-dst -uroot"
}

incremental() {
  pxb "rm -rf $MB/i0 $MB/i1"
  dump_xb i0 >/dev/null 2>&1
  q src "UPDATE shop.orders SET status='closed' WHERE id BETWEEN 100000 AND 119999"
  timed "incremental: 20,000 rows changed, 1%" dump_xb i1 "--backup-incremental-base=$MB/i0"
  size "full" $MB/i0; size "incremental" $MB/i1
  prepare_xb i0 --apply-redo-only >/dev/null 2>&1
  prepare_xb i0 "--prepare-incremental-from-dir=$MB/i1" >/dev/null 2>&1
  EXPECT=$(sums src); clear_dst; copy_xb i0 >/dev/null 2>&1; start_dst; same
}

pitr() { # backup, more writes, a mistake: go back to the moment before the mistake
  pxb "rm -rf $MB/p.sql $MB/ps $MB/px"
  dump_sql p 2>/dev/null; dump_shell ps "$THREADS" true >/dev/null; dump_xb px >/dev/null 2>&1; prepare_xb px >/dev/null 2>&1
  for i in $(seq 20); do echo "INSERT INTO shop.events VALUES ($((90000000+i)), 1, 'note', 'written after the backup', NOW());"; done | q_stdin
  local good; good=$(q src "SELECT @@gtid_executed"); EXPECT=$(sums src)
  q src "DELETE FROM shop.orders WHERE id < 50000"          # the mistake
  empty_dst; load_sql p;                                        echo "mysqldump + binlog:";  replay "$good"; same
  empty_dst; load_shell ps "$THREADS" all true >/dev/null;      echo "Shell + binlog:";      replay "$good"; same
  clear_dst; copy_xb px >/dev/null 2>&1; start_dst;             echo "XtraBackup + binlog:"; replay "$good"; same
}
q_stdin() { docker exec -i -e MYSQL_PWD=$PW "$P-src" mysql -h127.0.0.1 -uroot; }

summary() { # median of each label over all rounds
  sort -t"$(printf '\t')" -k1,1 -k2,2n "$RESULTS" | awk -F'\t' '
    function out(){ if(n) printf "%-55s %8s   (%d runs, %s to %s)\n", l, v[int((n+1)/2)], n, v[1], v[n] }
    $1!=l { out(); l=$1; n=0 } { v[++n]=$2 } END { out() }'
}
down() {
  docker rm -f "$P-src" "$P-dst" "$P-pxb" >/dev/null 2>&1 || true
  docker volume rm "$P-src" "$P-dst" "$P-backup" >/dev/null 2>&1 || true
  docker network rm "$P-net" >/dev/null 2>&1 || true
  rm -f "/tmp/$P.log" "/tmp/$P.ddl"
}
all() { rm -f "$RESULTS"; trap down EXIT; down; up; data; bench 1; table; ddl; incremental; pitr; summary; }

case "${1:-}" in
  up|data|bench|table|ddl|incremental|pitr|summary|down|all) "$@" ;;
  *) sed -n '2,5p' "$0"; exit 2 ;;
esac

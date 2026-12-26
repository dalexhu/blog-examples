#!/bin/sh
# When MySQL can use an index and when it can't. Needs only Docker.
set -eu
name=index-demo-$$
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -e MYSQL_DATABASE=shop mysql:8.4 >/dev/null
my() { docker exec -i "$name" mysql -h127.0.0.1 -uroot -N shop 2>&1; }
until echo 'SELECT 1' | my >/dev/null 2>&1; do sleep 1; done

echo "CREATE TABLE orders (id INT PRIMARY KEY, order_no VARCHAR(20), customer INT, status VARCHAR(10), created_at DATETIME, note CHAR(100) DEFAULT 'x',
  KEY (order_no), KEY (customer), KEY (created_at), KEY status_customer (status, customer));
SET cte_max_recursion_depth = 200000;
INSERT INTO orders (id, order_no, customer, status, created_at)
WITH RECURSIVE n AS (SELECT 1 i UNION ALL SELECT i + 1 FROM n WHERE i < 100000)
SELECT i, CAST(500000 + i AS CHAR), i % 5000, IF(i % 100 = 0, 'open', 'closed'), '2026-01-01' + INTERVAL i * 5 MINUTE FROM n;
CREATE TABLE import (order_no VARCHAR(20), other VARCHAR(20) COLLATE utf8mb4_general_ci); INSERT INTO import VALUES ('500007', '500007');
CREATE TABLE old_orders (id INT PRIMARY KEY, order_no VARCHAR(20) CHARACTER SET utf8mb3, note CHAR(100), KEY (order_no)) SELECT id, order_no, note FROM orders;
CREATE TABLE code (id INT PRIMARY KEY, v VARCHAR(20), KEY (v));
INSERT INTO code VALUES (1, '42'), (2, '042'), (3, '42abc'), (4, ' 42'), (5, '43'), (6, '9007199254740993');
ANALYZE TABLE orders, old_orders;" | my >/dev/null

row() { printf '%-58s%s\n' "$1" "$2"; }
# Rows that the server had to read for one query, from the session counters.
reads() {
  n=$(printf '%s\n' "$1; FLUSH STATUS; $1; SELECT 'reads', SUM(VARIABLE_VALUE) FROM performance_schema.session_status WHERE VARIABLE_NAME LIKE 'Handler_read%';" | my | sed -n 's/^reads.//p')
  [ -n "$n" ] || n=$(echo "$1" | my | grep -o 'ERROR .*' | cut -d' ' -f1-2,7-10 || true)
  if [ "${n%%[!0-9]*}" = "$n" ] && [ "$n" -ge 90000 ]; then n='every row (100000)'; fi
  row "${2:-$1}" "$n"
}
q='SELECT COUNT(note) FROM orders WHERE'
reads "$q order_no = '1'" >/dev/null # the first query also loads the table definition
echo '== rows read to answer the query'
for w in "order_no = '500007'" "order_no = 500007" "customer = '7'" \
  "DATE(created_at) = '2026-03-01'" "created_at >= '2026-03-01' AND created_at < '2026-03-02'" \
  "order_no LIKE '50000%'" "order_no LIKE '%0007'" "customer + 0 = 7" \
  "status = 'open' AND customer = 100" "status = 'closed'" "customer = 7 OR note = 'y'"; do reads "$q $w" "$w"; done
reads "SELECT COUNT(o.note) FROM import i STRAIGHT_JOIN orders o ON o.order_no = i.order_no" 'join, utf8mb4 to utf8mb4'
reads "SELECT COUNT(o.note) FROM import i STRAIGHT_JOIN old_orders o ON o.order_no = i.order_no" 'join, utf8mb4 to utf8mb3'
reads "SELECT COUNT(o.note) FROM import i STRAIGHT_JOIN old_orders o ON o.order_no = CONVERT(i.order_no USING utf8mb3)" 'the same, the other side converted by hand'
reads "SELECT COUNT(o.note) FROM import i STRAIGHT_JOIN orders o ON o.order_no = i.other" 'join, two collations'
echo 'ALTER TABLE orders ADD KEY by_day ((DATE(created_at))); ANALYZE TABLE orders' | my >/dev/null
reads "$q DATE(created_at) = '2026-03-01'" 'DATE(created_at) with an index on DATE(created_at)'

echo '== EXPLAIN, then SHOW WARNINGS'
echo "EXPLAIN $q order_no = 500007; SHOW WARNINGS;" | my | grep -m1 1739 | cut -f3

echo '== a number compared with a text column finds other rows'
echo "SELECT CONCAT('v = ''42''  finds  ', GROUP_CONCAT(QUOTE(v) ORDER BY id)) FROM code WHERE v = '42';
SELECT CONCAT('v = 42    finds  ', GROUP_CONCAT(QUOTE(v) ORDER BY id)) FROM code WHERE v = 42;
SELECT CONCAT('v = 9007199254740992 finds ', GROUP_CONCAT(QUOTE(v))) FROM code WHERE v = 9007199254740992;" | my
row 'UPDATE ... WHERE v = 42 on this table:' "$(echo "UPDATE code SET v = 'x' WHERE v = 42" | my || true)"

echo '== an update in an open transaction, then somebody updates another order'
for v in "'500007'" 500007; do
  echo "START TRANSACTION; UPDATE orders SET note = 'a' WHERE order_no = $v; DO SLEEP(5); ROLLBACK;" | my & open=$!; sleep 2
  r=$(echo "SET innodb_lock_wait_timeout = 1; UPDATE orders SET note = 'b' WHERE id = 90000; SELECT 'works';" | my || true)
  row "WHERE order_no = $v, the other update:" "${r%;*}"
  wait $open || { echo 'the open transaction failed, so the line above says nothing'; exit 1; }
  case "$v $r" in "'500007' works" | "500007 ERROR 1205"*) ;; *) echo 'not what the example is about'; exit 1;; esac
done

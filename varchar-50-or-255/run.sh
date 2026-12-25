#!/bin/bash
# Does it matter whether a column is VARCHAR(50) or VARCHAR(255)? Needs only Docker.
set -euo pipefail
name=varchar-demo-$$
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" --tmpfs /var/lib/mysql -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -e MYSQL_DATABASE=shop mysql:8.4 --performance-schema-consumer-events-statements-history=ON >/dev/null
my() { docker exec -i "$name" mysql -h127.0.0.1 -uroot --default-character-set=utf8mb4 -N shop 2>&1; }
until docker exec "$name" mysql -h127.0.0.1 -uroot shop -e 'SELECT 1' >/dev/null 2>&1; do sleep 0.5; done
row() { printf '%-44s%s\n' "$1" "$2"; }
try() { local r; r=$(echo "$2" | my) && row "$1" "${r:-works}" || row "$1" "$(grep -o 'ERROR.*' <<<"$r" | sed 's/ at line [0-9]*//' | cut -c1-150)"; }

echo 'SET SESSION cte_max_recursion_depth = 300000;
  CREATE TABLE src (id INT PRIMARY KEY, name VARCHAR(50)); INSERT INTO src WITH RECURSIVE n AS (SELECT 1 i UNION ALL SELECT i + 1 FROM n WHERE i < 200000) SELECT i, CONCAT("customer ", MD5(i)) FROM n;
  CREATE TABLE c50 (id INT PRIMARY KEY, name VARCHAR(50)); CREATE TABLE c255 (id INT PRIMARY KEY, name VARCHAR(255)); CREATE TABLE c5000 (id INT PRIMARY KEY, name VARCHAR(5000)); CREATE TABLE ch (id INT PRIMARY KEY, name CHAR(255));
  INSERT INTO c50 SELECT * FROM src; INSERT INTO c255 SELECT * FROM src; INSERT INTO c5000 SELECT * FROM src; INSERT INTO ch SELECT * FROM src;
  ANALYZE TABLE c50, c255, c5000, ch;' | my >/dev/null
echo '== 200,000 rows with the same 41 characters: size on disk'
for t in c50 c255 c5000 ch; do row "$(echo "SELECT COLUMN_TYPE FROM information_schema.columns WHERE table_schema = 'shop' AND table_name = '$t' AND column_name = 'name'" | my)" "$(echo "SELECT CONCAT(ROUND(FILE_SIZE / 1048576), ' MB') FROM information_schema.innodb_tablespaces WHERE NAME = 'shop/$t'" | my)"; done

echo '== memory for a query'
mem() { echo "$2 $3; SELECT CONCAT(ROUND(MAX_TOTAL_MEMORY / 1048576, 1), ' MB') FROM performance_schema.events_statements_history WHERE THREAD_ID = PS_CURRENT_THREAD_ID() AND SQL_TEXT LIKE '%FROM c%' ORDER BY EVENT_ID DESC LIMIT 1" | my | tail -1; }
for e in TempTable MEMORY; do for t in c50 c255 c5000; do
  row "GROUP BY, $e, $t" "$(mem x "SET internal_tmp_mem_storage_engine = $e, tmp_table_size = 1073741824, max_heap_table_size = 1073741824;" "SELECT COUNT(*) FROM (SELECT name, COUNT(*) FROM $t GROUP BY name) x")"; done; done
for t in c50 c255 c5000; do row "ORDER BY, $t" "$(mem x "SET sort_buffer_size = 268435456;" "SELECT COUNT(*) FROM (SELECT id, name, ROW_NUMBER() OVER (ORDER BY name) n FROM $t) x")"; done

echo '== making it longer without blocking anybody (ALGORITHM=INPLACE, LOCK=NONE)'
alter() { echo "DROP TABLE IF EXISTS a; CREATE TABLE a (name VARCHAR($1)) CHARSET $3" | my; try "$3: $1 to $2" "ALTER TABLE a MODIFY name VARCHAR($2), ALGORITHM=INPLACE, LOCK=NONE"; }
alter 50 63 utf8mb4; alter 50 64 utf8mb4; alter 50 255 utf8mb4; alter 64 255 utf8mb4; alter 50 255 latin1; alter 255 256 latin1; alter 100 50 utf8mb4
echo '== the same change without saying how: rows that were copied'
copied() { row "$1" "$(echo "$2; SELECT ROW_COUNT()" | my | tail -1)"; }
copied 'c50, from 50 to 63' 'ALTER TABLE c50 MODIFY name VARCHAR(63)'
copied 'c50, from 63 to 255' 'ALTER TABLE c50 MODIFY name VARCHAR(255)'
try 'copying while others write' 'ALTER TABLE c50 MODIFY name VARCHAR(50), ALGORITHM=COPY, LOCK=NONE'
echo '== MODIFY without repeating NOT NULL and DEFAULT'
echo "CREATE TABLE m (name VARCHAR(50) NOT NULL DEFAULT 'none'); ALTER TABLE m MODIFY name VARCHAR(60)" | my
try 'the column is now' "SELECT CONCAT(COLUMN_TYPE, ', nullable: ', IS_NULLABLE, ', default: ', IFNULL(COLUMN_DEFAULT, 'NULL')) FROM information_schema.columns WHERE table_schema = 'shop' AND table_name = 'm'"

echo '== the number counts characters, not bytes'
echo 'CREATE TABLE five (name VARCHAR(5))' | my
try '5 Chinese characters' "INSERT INTO five VALUES ('你好世界啊'); SELECT CONCAT(CHAR_LENGTH(name), ' characters, ', LENGTH(name), ' bytes') FROM five"
try '6 letters' "INSERT INTO five VALUES ('abcdef')"
echo '== limits'
try 'one VARCHAR(16383)' 'CREATE TABLE l1 (a VARCHAR(16383) NOT NULL)'
try 'VARCHAR(16383) and an INT' 'CREATE TABLE l2 (id INT NOT NULL, a VARCHAR(16383) NOT NULL)'
try 'index on VARCHAR(768)' 'CREATE TABLE l3 (a VARCHAR(768), KEY (a))'
try 'index on VARCHAR(769)' 'CREATE TABLE l4 (a VARCHAR(769), KEY (a))'

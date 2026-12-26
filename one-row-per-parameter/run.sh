#!/bin/bash
# One row per parameter, or one column per parameter? Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
name=parameter-demo-$$
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" --tmpfs /var/lib/mysql -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -e MYSQL_DATABASE=shop mysql:8.4 --performance-schema-consumer-events-statements-history=ON --innodb-buffer-pool-size=512M >/dev/null
my() { docker exec -i "$name" mysql -h127.0.0.1 -uroot --default-character-set=utf8mb4 -N shop 2>&1; }
until docker exec "$name" mysql -h127.0.0.1 -uroot shop -e 'SELECT 1' >/dev/null 2>&1; do sleep 0.5; done
row() { printf '%-50s%s\n' "$1" "$2"; }
# rows that the statement read
reads() { row "$1" "$(echo "FLUSH STATUS; DO (SELECT COUNT(*) FROM ($2) counted); SELECT FORMAT(SUM(VARIABLE_VALUE), 0) FROM performance_schema.session_status WHERE VARIABLE_NAME IN ('Handler_read_key', 'Handler_read_next', 'Handler_read_rnd', 'Handler_read_rnd_next', 'Handler_read_first', 'Handler_read_prev')" | my)"; }
# the devices it finds: the sorted ids must be the same for all queries, and as many as expected
found() {
  local ids n; ids=$(echo "SELECT id FROM (SELECT $2) f ORDER BY id" | my); n=$(grep -c . <<<"$ids" || true)
  [ -n "${same+x}" ] || same=$ids
  [ "$ids" = "$same" ] && [ "$n" = "$expected" ] || { echo "$1: $n devices instead of $expected, or not the same ones"; echo "$ids" | head -5; exit 1; }
  row "$1" "$n devices"
}
try() { local r; r=$(echo "$2" | my) || true; row "$1" "$(grep -o 'ERROR.*' <<<"$r" | sed 's/ at line [0-9]*//' | cut -c1-72 || true)$(grep -v ERROR <<<"$r" | tr '\t\n' ' ,' | sed 's/,$//' || true)"; }
my < setup.sql >/dev/null
pivot="MAX(CASE WHEN code = 'TEMPERATURE' THEN value END) temperature, MAX(CASE WHEN code = 'PRESSURE' THEN value END) pressure, MAX(CASE WHEN code = 'STATUS' THEN value END) status"
wide="SELECT device_id, $pivot FROM params GROUP BY device_id"

echo '== 50,000 devices with 10 parameters: size'
for t in params devices_wide devices_json; do row "$t" "$(echo "SELECT CONCAT(ROUND(SUM(FILE_SIZE) / 1048576), ' MB') FROM information_schema.innodb_tablespaces WHERE NAME = 'shop/$t'" | my)"; done
echo '== rows read to show one page of 20 devices'
reads 'one row per parameter, view over everything' "SELECT * FROM ($wide) w ORDER BY device_id LIMIT 20"
reads 'one row per parameter, find the 20 first' "SELECT device_id, $pivot FROM params WHERE device_id IN (SELECT id FROM (SELECT id FROM devices ORDER BY id LIMIT 20) x) GROUP BY device_id"
reads 'one column per parameter' 'SELECT id, temperature, pressure, status FROM devices_wide ORDER BY id LIMIT 20'
for limit in 95 99; do
  unset same; [ $limit = 95 ] && expected=20 || expected=0
  eav="FROM ($wide) w WHERE temperature + 0 > $limit AND status = 'fault'"
  joined="FROM params s JOIN params t ON t.device_id = s.device_id AND t.code = 'TEMPERATURE' WHERE s.code = 'STATUS' AND s.value = 'fault' AND t.value + 0 > $limit"
  columns="WHERE status = 'fault' AND temperature > $limit"
  echo "== status = fault and temperature above $limit: what is found"
  found 'one row per parameter, view over everything' "device_id id $eav"
  found 'one row per parameter, joined, index on value' "s.device_id id $joined"
  found 'one column per parameter, index' "id FROM devices_wide $columns"
  found 'JSON, index on two expressions' "id FROM devices_json $columns"
  echo '   the same ones all four times; rows read for it'
  reads 'one row per parameter, view over everything' "SELECT * $eav"
  reads 'one row per parameter, joined, index on value' "SELECT s.device_id $joined"
  reads 'one column per parameter, index' "SELECT id FROM devices_wide $columns"
  reads 'JSON, index on two expressions' "SELECT id FROM devices_json $columns"
done

echo '== everything is text'
try 'highest temperature, as text' "SELECT MAX(value) FROM (SELECT '9.5' value UNION SELECT '10.2' UNION SELECT '100.1') t"
try 'highest temperature, as a number' "SELECT MAX(value + 0) FROM (SELECT '9.5' value UNION SELECT '10.2' UNION SELECT '100.1') t"
echo '== what the database accepts'
try "code 'TEMPRATURE' (a typing error)" "INSERT INTO params (device_id, code, value) VALUES (1, 'TEMPRATURE', '20'); SELECT 'saved'"
try "temperature 'about 20'" "INSERT INTO params (device_id, code, value) VALUES (60001, 'TEMPERATURE', 'about 20'); SELECT 'saved'"
try "the same in a DECIMAL column" "INSERT INTO devices_wide (id, temperature) VALUES (60001, 'about 20'); SELECT 'saved'"
try "code 'TEMPRATURE' with a table of codes" "CREATE TABLE codes (code VARCHAR(30) PRIMARY KEY); INSERT INTO codes VALUES ('TEMPERATURE'); CREATE TABLE p2 (device_id INT, code VARCHAR(30), num DECIMAL(10,2), PRIMARY KEY (device_id, code), FOREIGN KEY (code) REFERENCES codes(code)); INSERT INTO p2 VALUES (1, 'TEMPRATURE', 20); SELECT 'saved'"
echo '== the same parameter saved twice (no unique key), 21 and then 9'
echo "CREATE TABLE twice (id INT AUTO_INCREMENT PRIMARY KEY, device_id INT, code VARCHAR(30), value VARCHAR(50)); INSERT INTO twice (device_id, code, value) VALUES (1, 'TEMPERATURE', '21'), (1, 'TEMPERATURE', '9')" | my
try 'the page shows' "SELECT MAX(CASE WHEN code = 'TEMPERATURE' THEN value END) FROM twice GROUP BY device_id"
echo '== a new parameter for all devices'
try 'one row per parameter: rows to insert' "INSERT INTO params (device_id, code, value) SELECT id, 'HUMIDITY', '50' FROM devices; SELECT ROW_COUNT()"
try 'one column: ADD COLUMN, ALGORITHM=INSTANT' "ALTER TABLE devices_wide ADD COLUMN humidity DECIMAL(10,2) DEFAULT 50, ALGORITHM=INSTANT; SELECT 'done, nothing copied'"

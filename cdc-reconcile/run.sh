#!/bin/sh
# Break a copied table in ways that nobody notices, and find the rows again.
set -eu
cd "$(dirname "$0")"
N="zlab-cdc-reconcile-$$"
trap 'docker rm -fv "$N" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$N" -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -v "$PWD:/x:ro" "${IMAGE:-mysql:8.4}" >/dev/null
sql() { docker exec -i "$N" mysql -N -B --default-character-set=utf8mb4 -e "$1"; }
until docker exec "$N" mysql -h127.0.0.1 -e 'SELECT 1' >/dev/null 2>&1; do sleep 1; done
docker exec "$N" sh -c 'mysql --default-character-set=utf8mb4 < /x/setup.sql'
compare() {
  rc=0; out=$(./compare.sh "$N") || rc=$?
  [ "$rc" -le 1 ] || exit "$rc"
  echo "$out" | sed 's/^/   /'
}
counts() { sql "SELECT CONCAT('   rows: source ', (SELECT COUNT(*) FROM src.orders), ', target ', (SELECT COUNT(*) FROM dst.orders))"; }

echo "== right after the copy"; counts; compare

echo "== one insert, one delete and one update never arrived"
sql "INSERT INTO src.orders VALUES (20001, 'new', NULL, 1, NOW());
     DELETE FROM src.orders WHERE id = 500;
     UPDATE src.orders SET note = 'changed' WHERE id = 777"
counts; compare

echo "== replay the missing part, twice, by primary key"
for i in 1 2; do
  sql "REPLACE INTO dst.orders SELECT * FROM src.orders WHERE id IN (777, 20001); DELETE FROM dst.orders WHERE id = 500"
done
compare

echo "== an old event arrives again after a newer one"
sql "UPDATE dst.orders SET note = 'ok' WHERE id = 777"; compare
sql "REPLACE INTO dst.orders SELECT * FROM src.orders WHERE id = 777"

echo "== the same moment, read in two time zones"
sql "SET time_zone = '+00:00'; SELECT CONCAT('   source ', paid_at) FROM src.orders WHERE id = 1;
     SET time_zone = '-07:00'; SELECT CONCAT('   target ', paid_at) FROM dst.orders WHERE id = 1"
compare

echo "== NULL turned into an empty string"
sql "UPDATE dst.orders SET note = '' WHERE id = 14"; compare

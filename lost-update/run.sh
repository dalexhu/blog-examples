#!/bin/bash
# Two people change the same row. Needs only Docker.
set -euo pipefail
name=lost-update-demo-$$
tmp=$(mktemp -d)
trap 'docker rm -fv "$name" "$name-pg" >/dev/null 2>&1 || true; rm -r "$tmp"' EXIT
docker run -d --name "$name" -e MYSQL_ALLOW_EMPTY_PASSWORD=1 -e MYSQL_DATABASE=shop mysql:8.4 >/dev/null
docker run -d --name "$name-pg" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine >/dev/null
my() { docker exec -i "$name" mysql -h127.0.0.1 -uroot -N shop 2>&1; }
pg() { docker exec -i "$name-pg" psql -h 127.0.0.1 -U postgres -qtA 2>&1; }
until echo 'SELECT 1' | my >/dev/null 2>&1; do sleep 1; done
until echo 'SELECT 1' | pg >/dev/null 2>&1; do sleep 1; done

schema='DROP TABLE IF EXISTS item; CREATE TABLE item (id INT PRIMARY KEY, stock INT, note VARCHAR(20), version INT, updated_at TIMESTAMP NULL);
INSERT INTO item VALUES (1, 10, NULL, 1, NULL);'
reset() { echo "$schema" | my; }
stock() { echo 'SELECT stock FROM item' | my; }
# Two sessions run the same SQL, the second one starts 0.3 s later. A session may only fail with one of the two
# errors that this example is about. If one of them never ran, 9 would look like a lost update.
ended() { # process, its output
  wait "$1" && ! grep -q ERROR "$2" || grep -qE 'Deadlock found|could not serialize' "$2" || { echo 'a session failed:'; cat "$2"; exit 1; } >&2
}
two() { (echo "$2" | $1 > "$tmp/a") & local a=$!; (sleep 0.3; echo "$2" | $1 > "$tmp/b") & local b=$!
        ended $a "$tmp/a"; ended $b "$tmp/b"; cat "$tmp/a" "$tmp/b" | grep ERROR || true; }
both() { two my "$1"; }
row() { printf '%-44s%s\n' "$1" "$2"; }

echo '== 10 in stock, two people sell one each at the same time (8 is right)'
body='SELECT stock INTO @s FROM item WHERE id = 1; DO SLEEP(1); UPDATE item SET stock = @s - 1 WHERE id = 1;'
reset; both "$body";                                            row 'read, then write'                      "$(stock)"
reset; both "START TRANSACTION; $body COMMIT;";                 row 'the same in a transaction'             "$(stock)"
reset; e=$(both "SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE; START TRANSACTION; $body COMMIT;")
row 'the same, SERIALIZABLE' "$(stock), one gets: ${e%%;*}"
reset; both "START TRANSACTION; ${body/id = 1;/id = 1 FOR UPDATE;} COMMIT;"; row 'read with FOR UPDATE'     "$(stock)"
reset; both 'DO SLEEP(1); UPDATE item SET stock = stock - 1 WHERE id = 1;'; row 'stock = stock - 1'         "$(stock)"

echo "$schema" | pg >/dev/null
pgbody='BEGIN ISOLATION LEVEL LEVEL_HERE; SELECT stock AS s FROM item WHERE id = 1 \gset
SELECT pg_sleep(1) \g /dev/null
UPDATE item SET stock = :s - 1 WHERE id = 1; COMMIT;'
for level in 'READ COMMITTED' 'REPEATABLE READ'; do
  echo 'UPDATE item SET stock = 10' | pg
  sql=${pgbody/LEVEL_HERE/$level}
  e=$(two pg "$sql")
  row "PostgreSQL, $level" "$(echo 'SELECT stock FROM item' | pg)${e:+, one gets: $e}"
done

echo '== a form: Ann and Bob both open version 1, Ann saves first'
save() { echo "UPDATE item SET note = '$1', version = version + 1 WHERE id = 1 AND version = $2; SELECT ROW_COUNT();" | my; }
reset; row 'Ann saves with version 1, rows changed:' "$(save Ann 1)"; row 'Bob saves with version 1, rows changed:' "$(save Bob 1)"
row 'the note is' "$(echo 'SELECT note FROM item' | my)"
echo '== the server ignores the version from the form and reads it again'
reset; save Ann 1 >/dev/null; v=$(echo 'SELECT version FROM item' | my)
row 'Bob saves, rows changed:' "$(save Bob "$v")"; row 'the note is' "$(echo 'SELECT note FROM item' | my)"
echo '== updated_at instead of a version, whole seconds'
at() { echo "SET timestamp = $1; UPDATE item SET note = '$2', updated_at = NOW() WHERE id = 1 AND updated_at = FROM_UNIXTIME($3); SELECT ROW_COUNT();" | my; }
reset; echo 'UPDATE item SET updated_at = FROM_UNIXTIME(1700000000)' | my
row 'Ann saves in the same second, rows changed:' "$(at 1700000000.2 Ann 1700000000)"
row 'Bob saves in the same second, rows changed:' "$(at 1700000000.8 Bob 1700000000)"
echo '== 0 rows changed does not always mean a conflict'
reset; echo "UPDATE item SET note = 'x'" | my
row 'write the same note again, rows changed:' "$(echo "UPDATE item SET note = 'x' WHERE id = 1; SELECT ROW_COUNT();" | my)"

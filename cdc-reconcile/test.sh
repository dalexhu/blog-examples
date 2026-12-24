#!/bin/sh
# Small tables where compare.sh must give one exact answer and exit code. Needs only Docker.
set -eu
cd "$(dirname "$0")"
COMPARE=${COMPARE:-./compare.sh}
N="zlab-cdc-test-$$"; T=$(mktemp -d)
trap 'docker rm -fv "$N" >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
docker run -d --name "$N" -e MYSQL_ALLOW_EMPTY_PASSWORD=1 "${IMAGE:-mysql:8.4}" >/dev/null
sql() { docker exec -i "$N" mysql -N -B --default-character-set=utf8mb4 -e "$1"; }
until docker exec "$N" mysql -h127.0.0.1 -e 'SELECT 1' >/dev/null 2>&1; do sleep 1; done
C="(id INT PRIMARY KEY, customer VARCHAR(40), note VARCHAR(40), weight DOUBLE, paid_at TIMESTAMP NULL)"
sql "CREATE DATABASE src; CREATE DATABASE dst;
     CREATE TABLE src.orders $C CHARACTER SET utf8mb4; CREATE TABLE dst.orders $C CHARACTER SET utf8mb4"

bad=0
# $1 name, $2 expected exit code, $3 expected lines about rows, $4 container
check() {
  rc=0; "$COMPARE" "${4:-$N}" > "$T/out" 2> "$T/err" || rc=$?
  got=$(grep '^  id' "$T/out" | sed 's/^  //' | paste -s -d, - || true)
  [ "$rc" = 2 ] && grep -q identical "$T/out" && got="says identical"
  if [ "$rc" = "$2" ] && [ "$got" = "$3" ]; then echo "ok    $1"
  else bad=$((bad + 1)); echo "FAIL  $1: exit $rc '$got', expected $2 '$3'"; fi
}
t() { sql "TRUNCATE src.orders; TRUNCATE dst.orders; $4"; check "$1" "$2" "$3"; }
s="INSERT INTO src.orders VALUES"; d="INSERT INTO dst.orders VALUES"; r="'a', 'n', 1, '2026-01-01'"

t "both tables empty" 0 "" "DO 1"
t "source empty, target has a row" 1 "id 42 only in the target" "$d (42, $r)"
t "target empty, source has a row" 1 "id 42 missing in the target" "$s (42, $r)"
t "other rows equal, extra row in the target" 1 "id 42 only in the target" "$s (1, $r), (2, $r); $d (1, $r), (2, $r), (42, $r)"
t "other rows equal, extra row in the source" 1 "id 42 missing in the target" "$s (1, $r), (2, $r), (42, $r); $d (1, $r), (2, $r)"
t "both directions at once" 1 "id 1 missing in the target,id 42 only in the target" "$s (1, $r); $d (42, $r)"
t "a separator inside a value" 1 "id 1 different" "$s (1, 'Alex|Hu', 'Canada', 1, NULL); $d (1, 'Alex', 'Hu|Canada', 1, NULL)"
t "a value that looks like a length" 1 "id 1 different" "$s (1, 'a|1:b', 'c', 1, NULL); $d (1, 'a', 'b|1:c', 1, NULL)"
t "NULL and the text N" 1 "id 1 different" "$s (1, 'a', NULL, 1, NULL); $d (1, 'a', 'N', 1, NULL)"
t "NULL and the text <null>" 1 "id 1 different" "$s (1, 'a', NULL, 1, NULL); $d (1, 'a', '<null>', 1, NULL)"
t "NULL and an empty text" 1 "id 1 different" "$s (1, 'a', NULL, 1, NULL); $d (1, 'a', '', 1, NULL)"
t "NULL in the other column" 1 "id 1 different" "$s (1, NULL, 'ok', 1, NULL); $d (1, 'ok', NULL, 1, NULL)"
t "equal rows with accents and NULL" 0 "" "$s (1, 'café 中', NULL, 0.1, NULL); $d (1, 'café 中', NULL, 0.1, NULL)"

check "container cannot be reached" 2 "" "$N-missing"
sql "RENAME TABLE dst.orders TO dst.away"; check "table missing on one side" 2 ""; sql "RENAME TABLE dst.away TO dst.orders"
# a docker that answers twice and then breaks: the second look at the rows must fail too
sql "$s (9, $r)"; REAL=$(command -v docker); mkdir "$T/bin"
printf '#!/bin/sh\necho x >> "%s/calls"\n[ "$(wc -l < "%s/calls")" -le 2 ] || exit 1\nexec "%s" "$@"\n' "$T" "$T" "$REAL" > "$T/bin/docker"
chmod +x "$T/bin/docker"; OLD=$PATH; PATH="$T/bin:$PATH"; check "connection lost halfway" 2 ""; PATH=$OLD

[ "$bad" = 0 ] && echo "all passed" || { echo "$bad failed"; exit 1; }

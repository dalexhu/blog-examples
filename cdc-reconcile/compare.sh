#!/bin/sh
# Compare src.orders with dst.orders: first 16 buckets, then only the rows of the buckets that differ.
# Usage: compare.sh <container>. Exit 0: identical, 1: different, anything else: the check itself failed.
# The queries run separately on each side, so the two databases could be on different servers.
set -eu
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
q() { docker exec "$BOX" mysql -N -B --default-character-set=utf8mb4 -e "SET time_zone = '+00:00'; $1"; }
BOX=$1

# One text per row, built the same way on both sides. NULL gets a mark of its own.
ROW="CONCAT_WS('|', id,
  IFNULL(CONVERT(customer USING utf8mb4), '<null>'), IFNULL(CONVERT(note USING utf8mb4), '<null>'),
  IFNULL(FORMAT(weight, 6), '<null>'), IFNULL(CAST(paid_at AS CHAR), '<null>'))"

buckets() { q "SELECT MOD(CRC32(id), 16) b, COUNT(*), SUM(CRC32($ROW)) FROM $1.orders GROUP BY b ORDER BY b"; }
rows()    { q "SELECT id, CRC32($ROW) FROM $1.orders WHERE MOD(CRC32(id), 16) IN ($2) ORDER BY id"; }

buckets src > "$T/s"; buckets dst > "$T/d"
# No rows and no answer look the same. Never call that identical.
[ -s "$T/s" ] && [ -s "$T/d" ] || { echo "the check failed: one side gave no answer" >&2; exit 2; }
rc=0; diff "$T/s" "$T/d" > "$T/diff" || rc=$?
[ "$rc" = 0 ] && { echo "identical"; exit 0; }
[ "$rc" = 1 ] || { echo "the check failed: diff says $rc" >&2; exit 2; }

bad=$(awk '/^[<>]/ {print $2}' "$T/diff" | sort -nu | paste -s -d, -)
rows src "$bad" > "$T/s"; rows dst "$bad" > "$T/d"
echo "$(echo "$bad" | tr ',' '\n' | wc -l | tr -d ' ') of 16 buckets differ, $(wc -l < "$T/s" | tr -d ' ') rows read again"
awk 'NR == FNR {s[$1] = $2; next}
     !($1 in s) {print $1, "only in the target"; next}
     {if (s[$1] != $2) print $1, "different"; delete s[$1]}
     END {for (i in s) print i, "missing in the target"}' "$T/s" "$T/d" | sort -n | sed 's/^/  id /'
exit 1

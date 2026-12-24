#!/bin/sh
# Compare src.orders with dst.orders: first 16 buckets, then only the rows of the buckets that differ.
# Usage: compare.sh <container>. Exit 0: identical, 1: different, 2: the check itself failed.
# The queries run separately on each side, so the two databases could be on different servers.
set -eu
BOX=$1
fail() { echo "the check failed: $1" >&2; exit 2; }
T=$(mktemp -d) || fail "no temporary directory"; trap 'rm -rf "$T"' EXIT
q() { docker exec "$BOX" mysql -N -B --default-character-set=utf8mb4 -e "SET time_zone = '+00:00'; $1"; }

# One text per row, built the same way on both sides. Every value carries its length, so that
# 'a|b','c' and 'a','b|c' stay different, and NULL is an N, which no value can look like.
f() { echo "IF($1 IS NULL, 'N', CONCAT(LENGTH(CONVERT($1 USING utf8mb4)), ':', CONVERT($1 USING utf8mb4)))"; }
ROW="CONCAT_WS('|', id, $(f customer), $(f note), $(f 'FORMAT(weight, 6)'), $(f 'CAST(paid_at AS CHAR)'))"

buckets() { q "SELECT MOD(CRC32(id), 16) b, COUNT(*), SUM(CRC32($ROW)) FROM $1.orders GROUP BY b ORDER BY b"; }
rows()    { q "SELECT id, CRC32($ROW) FROM $1.orders WHERE MOD(CRC32(id), 16) IN ($2) ORDER BY id"; }

# An empty table is an answer, a failed query is not. Only the exit code tells them apart.
buckets src > "$T/s" || fail "cannot read the source"
buckets dst > "$T/d" || fail "cannot read the target"
rc=0; diff "$T/s" "$T/d" > "$T/diff" || rc=$?
[ "$rc" = 0 ] && { echo "identical"; exit 0; }
[ "$rc" = 1 ] || fail "diff says $rc"

bad=$(awk '/^[<>]/ {print $2}' "$T/diff" | sort -nu | paste -s -d, -)
rows src "$bad" > "$T/s" || fail "cannot read the source"
rows dst "$bad" > "$T/d" || fail "cannot read the target"
echo "$(echo "$bad" | tr ',' '\n' | wc -l | tr -d ' ') of 16 buckets differ, $(wc -l < "$T/s" | tr -d ' ') rows read again"
# Ask for the file name: NR == FNR is also true for the second file when the first one is empty.
awk 'FILENAME == ARGV[1] {s[$1] = $2; next}
     !($1 in s) {print $1, "only in the target"; next}
     {if (s[$1] != $2) print $1, "different"; delete s[$1]}
     END {for (i in s) print i, "missing in the target"}' "$T/s" "$T/d" > "$T/out" || fail "awk"
sort -n "$T/out" | sed 's/^/  id /'
exit 1

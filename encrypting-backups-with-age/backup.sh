#!/usr/bin/env bash
# Runs on the "backup host". It has the recipients (public keys) and nothing else.
set -euo pipefail

name=$1
out=/nas/$name.sql.gz.age
expected=$(grep -c '^age1' /recipients.txt)

trap 'rm -f "$out.partial" /tmp/plain.sha256 /tmp/verdict' EXIT

# tee copies the stream to the hash and to a check; no plaintext dump is written.
sqlite3 /data/app.db .dump |
  tee >(sha256sum | cut -d' ' -f1 > /tmp/plain.sha256) \
      >(awk '/^\/\*\*.*ERROR/ { e++ } { last = $0 } END { print e+0, last }' > /tmp/verdict) |
  gzip |
  age -R /recipients.txt -o "$out.partial"

# The two side processes may finish a moment later than the pipeline.
for _ in 1 2 3 4 5; do [ -s /tmp/plain.sha256 ] && [ -s /tmp/verdict ] && break; sleep 1; done

# pipefail is not enough: with a damaged database, sqlite3 .dump still exits 0 and
# still ends with COMMIT;. The error only shows as a comment inside the dump.
# (For mysqldump, check that the last line starts with "-- Dump completed".)
[ "$(cat /tmp/verdict)" = '0 COMMIT;' ] || { echo "the dump is incomplete" >&2; exit 1; }

# A misread recipients file must not go unnoticed until the restore.
found=$(age-inspect --json "$out.partial" | jq '.stanza_types | length')
[ "$found" = "$expected" ] || { echo "expected $expected recipients, found $found" >&2; exit 1; }

mv "$out.partial" "$out"
(cd /nas && sha256sum "$name.sql.gz.age" > "$name.sha256")
cp /tmp/plain.sha256 "/nas/$name.plain.sha256"
echo "wrote $name.sql.gz.age for $found recipients"

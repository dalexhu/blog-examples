#!/usr/bin/env bash
# Runs on the "restore host", the only place with a private key.
set -euo pipefail

name=$1
key=$2
rm -f /tmp/restored.db

(cd /nas && sha256sum -c "$name.sha256")

# Decrypt fully before importing: a damaged file fails only at the damaged part,
# after age has already written everything in front of it.
age -d -i "$key" "/nas/$name.sql.gz.age" | gunzip > /tmp/dump.sql
[ "$(sha256sum < /tmp/dump.sql | cut -d' ' -f1)" = "$(cat "/nas/$name.plain.sha256")" ]
echo "plaintext hash matches"

sqlite3 /tmp/restored.db < /tmp/dump.sql
echo "integrity: $(sqlite3 /tmp/restored.db 'pragma integrity_check')"
echo "rows: $(sqlite3 /tmp/restored.db 'select count(*) from orders')"

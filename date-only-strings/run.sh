#!/usr/bin/env bash
# The same date-only string in three time zones: reading it, and sending it back.
set -euo pipefail
cd "$(dirname "$0")"
for tz in America/Edmonton UTC Asia/Shanghai; do
  docker run --rm -e TZ=$tz -v "$PWD/dates.mjs:/dates.mjs:ro" node:24-alpine node /dates.mjs
done

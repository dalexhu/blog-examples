#!/bin/sh
# Averages, percentiles, and what Prometheus makes of them. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" node:24-alpine node /src/demo.mjs
echo '== Prometheus, in seconds'
sed -n 's/^ *- expr: //p; s/.*value: \(.*\) }]/    \1/p' buckets.test.yml
printf 'promtool says: '
docker run --rm -v "$PWD:/src:ro" --entrypoint promtool prom/prometheus:v3.5.0 test rules /src/buckets.test.yml 2>&1 | grep -oE 'SUCCESS|FAILED'

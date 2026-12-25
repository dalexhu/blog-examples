#!/bin/sh
# Element Plus form rules in Vitest. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work node:24-alpine sh -euc '
  cp /src/* .
  npm install --silent --no-audit --no-fund
  node demo.mjs'

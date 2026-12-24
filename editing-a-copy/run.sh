#!/bin/sh
# An edit form and the row behind it. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work node:24-alpine sh -euc '
  cp /src/package.json /src/demo.mjs .
  npm install --silent --no-audit --no-fund
  node demo.mjs'

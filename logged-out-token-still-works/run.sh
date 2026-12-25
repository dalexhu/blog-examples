#!/bin/sh
# What logging out does to a JWT. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work node:24-alpine sh -euc '
  cp /src/*.mjs /src/package.json .
  npm install --silent --no-audit --no-fund
  node demo.mjs'

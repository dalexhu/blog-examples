#!/bin/sh
# Which test notices a renamed field? Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" node:24-alpine sh -euc '
  cp -r /src /app
  cd /app
  npm install --silent --no-audit --no-fund --no-save ajv@8.17.1
  node demo.mjs'

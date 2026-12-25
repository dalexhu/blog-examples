#!/bin/sh
# Three locks that all pass a simple test, and the tokens an agent loop uses. Needs only Docker.
set -eu
cd "$(dirname "$0")"
name=agent-demo-$$
trap 'docker rm -fv "$name-db" "$name-cache" >/dev/null 2>&1 || true; docker network rm "$name" >/dev/null 2>&1 || true' EXIT
docker network create "$name" >/dev/null
docker run -d --name "$name-db" --network "$name" --network-alias db -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine >/dev/null
docker run -d --name "$name-cache" --network "$name" --network-alias cache redis:7-alpine >/dev/null
docker run --rm --network "$name" -v "$PWD:/src:ro" -w /work node:24-alpine sh -euc '
  cp /src/demo.mjs /src/package.json .
  npm install --silent --no-audit --no-fund
  node demo.mjs'

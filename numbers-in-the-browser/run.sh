#!/bin/sh
# Numbers in JavaScript. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" node:24-alpine node /src/demo.mjs

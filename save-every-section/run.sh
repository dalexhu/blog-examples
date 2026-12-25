#!/bin/sh
# Saving a form with several sections. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /src node:24-alpine node demo.mjs

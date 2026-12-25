#!/bin/sh
# API tests that live next to the code. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" node:24-slim bash /src/demo.sh

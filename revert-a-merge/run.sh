#!/bin/sh
# A merge is reverted, repaired, and merged again. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" --entrypoint sh alpine/git:v2.49.1 /src/demo.sh

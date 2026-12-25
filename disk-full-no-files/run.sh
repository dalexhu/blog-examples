#!/bin/sh
# df says the disk is full, du finds nothing. Needs only Docker.
set -eu
cd "$(dirname "$0")"
# The container may mount file systems of its own; they live in memory and are gone afterwards.
docker run --rm --cap-add SYS_ADMIN --security-opt apparmor=unconfined -v "$PWD:/src:ro" debian:13-slim bash /src/demo.sh

#!/bin/sh
# Which layer of unit tests notices which mistake? Needs only Docker.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
docker run --rm -v "$PWD:/src:ro" "$IMAGE" sh /src/demo.sh

#!/bin/sh
# An old jar with another version of a library hidden inside. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work maven:3.9-eclipse-temurin-21 bash /src/inside.sh

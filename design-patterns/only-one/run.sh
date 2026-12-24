#!/bin/sh
# Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work eclipse-temurin:21-jdk sh -euc 'javac -d out /src/OnlyOne.java && java -cp out OnlyOne'

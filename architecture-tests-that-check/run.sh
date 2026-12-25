#!/bin/sh
# What does an architecture test notice, and what not? Needs only Docker.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
docker run --rm -v "$PWD:/src:ro" "$IMAGE" sh -euc '
  cp -r /src /w
  cd /w
  mvn -q -B compile exec:java'

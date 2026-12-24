#!/bin/sh
# When @Transactional works and when it is silently ignored. Needs only Docker.
set -eu
cd "$(dirname "$0")"
echo "building (the first run downloads the libraries)"
docker run --rm -v "$PWD:/src:ro" "${MAVEN:-maven:3.9-eclipse-temurin-21}" sh -c '
  cp -r /src /w && cd /w && { mvn -q -B package > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }; }
  java -XX:TieredStopAtLevel=1 -jar target/app.jar'

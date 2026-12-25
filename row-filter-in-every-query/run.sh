#!/bin/sh
# A condition is added to every query. Which ones does it miss? Needs only Docker.
set -eu
cd "$(dirname "$0")"
echo "building (the first run downloads the libraries)"
docker run --rm -v "$PWD:/src:ro" "${MAVEN:-maven:3.9-eclipse-temurin-21}" sh -c '
  cp -r /src /w && cd /w && { mvn -q -B package dependency:copy-dependencies > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }; }
  java -cp "target/app.jar:target/dependency/*" demo.App 2>&1'

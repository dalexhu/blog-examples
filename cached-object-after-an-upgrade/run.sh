#!/bin/sh
# An object is stored, the class changes, and the object is read again. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" "${MAVEN:-maven:3.9-eclipse-temurin-21}" sh -c '
  mkdir /w && cd /w
  { mvn -q -B dependency:copy -Dartifact=com.fasterxml.jackson.core:jackson-databind:2.20.0 -DoutputDirectory=lib &&
    mvn -q -B dependency:copy -Dartifact=com.fasterxml.jackson.core:jackson-core:2.20.0 -DoutputDirectory=lib &&
    mvn -q -B dependency:copy -Dartifact=com.fasterxml.jackson.core:jackson-annotations:2.20 -DoutputDirectory=lib &&
    mvn -q -B dependency:copy -Dartifact=tools.jackson.core:jackson-databind:3.0.0 -DoutputDirectory=lib &&
    mvn -q -B dependency:copy -Dartifact=tools.jackson.core:jackson-core:3.0.0 -DoutputDirectory=lib; } > log 2>&1 || { tail -30 log; exit 1; }
  java -cp "lib/*" /src/Demo.java 2>&1'
docker run --rm -v "$PWD:/src:ro" --entrypoint sh redis:7-alpine /src/versions.sh

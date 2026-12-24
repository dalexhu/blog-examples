#!/bin/sh
# Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work maven:3.9-eclipse-temurin-21 sh -euc '
  mvn -q -B dependency:copy -Dartifact=org.projectlombok:lombok:1.18.42 -DoutputDirectory=lib >/dev/null
  javac -cp lib/lombok-1.18.42.jar -proc:full -d out /src/Creating.java 2>warnings || { cat warnings; exit 1; }
  java -cp out Creating
  echo "== what the compiler said about Lombok"
  grep -m1 "warning:.*Builder" warnings | sed "s/^[^:]*:[0-9]*: //"'

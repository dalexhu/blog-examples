#!/bin/sh
# What is left of some classic patterns in Java 21. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work eclipse-temurin:21-jdk sh -euc '
  javac -d out /src/Today.java /src/Shapes.java
  java -cp out Today; java -cp out Shapes
  echo "== add a kind of payment and compile again"
  sed "s|//NEW ||" /src/Shapes.java > Shapes.java
  # The exact reason counts: any other error would prove nothing.
  if javac -XDrawDiagnostics -d out2 Shapes.java > raw 2>&1; then echo "compiled, but should not"; exit 1; fi
  grep -q compiler.err.not.exhaustive raw && grep -qx "1 error" raw || { cat raw; exit 1; }
  javac -J-Duser.language=en -d out2 Shapes.java 2>&1 | grep error'

#!/bin/sh
# Virtual threads on Java 21 and 25, and a few other parts of Java 25. Needs only Docker.
set -eu
cd "$(dirname "$0")"
java() { image=$1; shift; docker run --rm --cpus 2 -v "$PWD:/src:ro" -w /tmp "eclipse-temurin:$image-jdk" "$@"; }
java 21 java -XX:ActiveProcessorCount=2 /src/Threads.java
echo
java 25 java -XX:ActiveProcessorCount=2 /src/Threads.java
echo
java 25 java --enable-preview --source 25 /src/Scope.java 2>/dev/null
echo
java 25 sh -euc '
  echo "object headers, default:  $(java /src/Small.java)"
  echo "object headers, compact:  $(java -XX:+UseCompactObjectHeaders /src/Small.java)"
  sh /src/startup.sh'

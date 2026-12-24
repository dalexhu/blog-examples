#!/bin/sh
# Build and test the example in a throwaway Maven container, then try a forbidden import.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
CACHE=zlab-dip-m2
trap 'docker volume rm "$CACHE" >/dev/null 2>&1 || true' EXIT

docker run --rm -i --name "zlab-dip-$$" -v "$PWD:/src:ro" -v "$CACHE:/root/.m2" "$IMAGE" sh -eu <<'SH'
cp -r /src /w; cd /w
echo "== build and test (the first run downloads the libraries)"
mvn -q -B test > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
grep -h '^RESULT' /tmp/log | sed 's/^RESULT /  /'

echo "== orders imports shipping"
cp upward/OrderReport.java.txt orders/src/main/java/example/shop/orders/OrderReport.java
if mvn -q -B -pl orders compile > /tmp/log 2>&1; then echo "   compiled?!"; exit 1; fi
grep -m1 -o 'package .* does not exist' /tmp/log | sed 's/^/   does not compile: /'
rm orders/src/main/java/example/shop/orders/OrderReport.java

echo "== orders also declares shipping as a dependency"
sed -i 's#</project>#<dependencies><dependency><groupId>example.shop</groupId><artifactId>shipping</artifactId><version>1</version></dependency></dependencies></project>#' orders/pom.xml
if mvn -q -B compile > /tmp/log 2>&1; then echo "   built?!"; exit 1; fi
grep -m1 -o 'The projects in the reactor contain a cyclic reference' /tmp/log | sed 's/^/   Maven refuses: /'
SH

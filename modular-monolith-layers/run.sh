#!/bin/sh
# Build a small modular monolith in a throwaway Maven container, then break its rules one at a time.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
CACHE="zlab-layers-m2-$$"
trap 'docker volume rm "$CACHE" >/dev/null 2>&1 || true' EXIT

docker run --rm -i --name "zlab-layers-$$" -v "$PWD:/src:ro" -v "$CACHE:/root/.m2" "$IMAGE" sh -eu <<'SH'
cp -r /src /w; cd /w
java=src/main/java/example/shop
results() { grep -h '^RESULT' /tmp/log | sed 's/^RESULT /   /' | sort; }

echo "== build and test (the first run downloads the libraries)"
mvn -q -B test > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
results

echo "== billing uses shipping, the module beside it"
cp breaks/ShipFirst.java.txt billing/$java/billing/service/ShipFirst.java
if mvn -q -B -o compile > /tmp/log 2>&1; then echo "   compiled?!"; exit 1; fi
grep -m1 -o 'package .* does not exist' /tmp/log | sed 's/^/   compiler: /'
rm billing/$java/billing/service/ShipFirst.java

echo "== a controller calls the mapper directly"
cp breaks/ShortcutController.java.txt orders/$java/orders/controller/ShortcutController.java
mvn -q -B -o compile && echo "   compiler: nothing to say"
if mvn -q -B -o test > /tmp/log 2>&1; then echo "   passed?!"; exit 1; fi
grep -m1 -o "Architecture Violation.*" /tmp/log | sed 's/^/   test: /'
rm orders/$java/orders/controller/ShortcutController.java

echo "== billing uses org, which its pom does not list"
cp breaks/InvoiceName.java.txt billing/$java/billing/service/InvoiceName.java
rm -rf orders/target   # the class file of the last try
mvn -q -B -o compile && echo "   compiler: nothing to say"
if mvn -q -B -o test > /tmp/log 2>&1; then echo "   passed?!"; exit 1; fi
grep -m1 -o 'billing uses org[^]]*' /tmp/log | sed 's/^/   test: /'
rm billing/$java/billing/service/InvoiceName.java

echo "== change foundation, then build only the app"
rm -rf billing/target
mvn -q -B install -DskipTests > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
sed -i 's/"\$" + /"CAD " + /' foundation/$java/foundation/Money.java
mvn -q -B -o -pl app test -Dtest=AppTest > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
echo "   -pl app:     $(results | grep -o 'invoice [^|]*')"
mvn -q -B -o -pl app -am test -Dtest=AppTest -Dsurefire.failIfNoSpecifiedTests=false > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
echo "   -pl app -am: $(results | grep -o 'invoice [^|]*')"
SH

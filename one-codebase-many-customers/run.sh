#!/bin/sh
# Build one jar in a throwaway Maven container and run it for two made-up customers.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
CACHE="zlab-customers-m2-$$"
trap 'docker volume rm "$CACHE" >/dev/null 2>&1 || true' EXIT

docker run --rm -i --name "zlab-customers-$$" -v "$PWD:/src:ro" -v "$CACHE:/root/.m2" "$IMAGE" sh -eu <<'SH'
cp -r /src /w; cd /w; rm -rf target
echo "== build and test once (the first run downloads the libraries)"
mvn -q -B package > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
sum=$(sha256sum target/reports.jar | cut -c1-12)
echo "   reports.jar $sum"

# Whoever creates a database writes down whose it is.
h2=$(find /root/.m2 -name 'h2-*.jar' | head -1)
for c in acme globex; do
  java -cp "$h2" org.h2.tools.Shell -url "jdbc:h2:/tmp/$c" -user sa \
    -sql "CREATE TABLE database_owner AS SELECT '$c' AS customer" > /dev/null
done
start() { DB_URL="jdbc:h2:/tmp/$1" java -jar target/reports.jar; }
refused() {
  if start "$1" > /tmp/log 2>&1; then echo "   started?!"; exit 1; fi
  grep -m1 -oE "$2" /tmp/log > /tmp/why || { head -20 /tmp/log; exit 1; }
  sed 's/^/   does not start: /' /tmp/why
}

for c in acme globex; do
  echo "== the same jar for $c"
  CUSTOMER=$c start $c > /tmp/log 2>&1 || { head -20 /tmp/log; exit 1; }
  sed 's/^/   /' /tmp/log
done

echo "== no customer given"
refused acme 'customer/[$][{]CUSTOMER[}].yml.* does not exist'
echo "== a customer that does not exist"
CUSTOMER=initech refused acme "customer/initech.yml.* does not exist"
echo "== globex with the database of acme"
CUSTOMER=globex refused acme "this database belongs to acme, the program runs for globex"

echo "== somebody writes if (customer is acme)"
cp breaks/WeeklyMail.java.txt src/main/java/example/reports/WeeklyMail.java
if mvn -q -B -o test > /tmp/log 2>&1; then echo "   passed?!"; exit 1; fi
grep -m1 -oE 'customer name in business code: .*\]' /tmp/log | sed 's/^/   test: /'
rm src/main/java/example/reports/WeeklyMail.java

echo "== a new feature is missing in one profile"
sed -i 's/    photo-page: false/    photo-page: false\n    signature: true/' src/main/resources/customer/acme.yml
if mvn -q -B -o test > /tmp/log 2>&1; then echo "   passed?!"; exit 1; fi
grep -m1 -o 'profiles list different features' /tmp/log | sed 's/^/   test: /'
SH

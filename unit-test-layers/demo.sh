#!/bin/sh
# Runs inside the container: put one mistake into the code at a time and see which test class notices.
set -eu
cp -r /src /w; cd /w
src=src/main/java/example/billing
test=src/test/java/example/billing

round() { # what was changed
  mvn -q -B -o test > /tmp/log 2>&1 && ok=1 || ok=0
  grep -q 'COMPILATION ERROR' /tmp/log && { cat /tmp/log; exit 1; }
  echo "== $1"
  if [ $ok = 1 ]; then echo "   everything is green"; else
    grep -l -E '(FAILURE|ERROR)!' target/surefire-reports/*.txt | sed 's/.*billing\./   noticed by /; s/\.txt//'
  fi
  cp -r /src/src /w/   # put the original back
}

mvn -q -B test > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }
echo "== no mistakes"; echo "   everything is green"

sed -i 's/cents >= 10_000/cents > 10_000/' $src/Discount.java
round 'a limit is off by one'
sed -i 's/order.cents() \* rate/order.cents() * rate * rate/' $src/StandardPricing.java
round 'the rate is applied twice'
sed -i 's/filter(p -> p.supports(order))/filter(p -> true)/' $src/Billing.java
round 'the first pricing is always used'
sed -i 's/result.failed().add(order.id());/throw e;/' $src/Billing.java
round 'one bad order stops all the others'

# The rule between two layers changes: no rate now means -1. The test of that layer is changed with it.
sed -i 's/throw new IllegalStateException("no rate for " + order.currency());/return -1;/' $src/StandardPricing.java
sed -i 's/assertThrows(IllegalStateException.class,/assertEquals(-1,/; s/() -> new StandardPricing/new StandardPricing/' $test/StandardPricingTest.java
round 'no rate returns -1 instead of throwing, and its own test is updated'

echo "== which classes does mvn test run?"
ran() { rm -rf target/surefire-reports; mvn -q -B -o test > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }
  if ls target/surefire-reports/*DatabaseIT* > /dev/null 2>&1; then echo "   $1: part of DatabaseIT runs"; else echo "   $1: DatabaseIT stays out"; fi; }
ran 'surefire as it comes          '
sed -i 's#<!--EXCLUDES-->#<configuration><excludes><exclude>**/*IT.java</exclude></excludes></configuration>#' pom.xml
ran 'with an exclude for *IT.java  '
sed -i 's#</excludes>#<exclude>**/*$*</exclude></excludes>#' pom.xml
ran 'and one for nested classes too'

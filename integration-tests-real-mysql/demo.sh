#!/bin/sh
# Runs inside the Maven container: one mistake at a time, and which kind of test notices.
set -eu
cp -r /src /w; cd /w
store=src/main/java/example/MySqlStore.java
it=src/test/java/example/ScenarioIT.java

t() { mvn -q -B -o surefire:test -DtrimStackTrace=true "$@" > /tmp/log 2>&1; }
result() { if [ "$1" = 0 ]; then echo green; else echo RED; fi; }
back() { cp -r /src/src /w/; }
build() { mvn -q -B -o test-compile > /tmp/build 2>&1 || { cat /tmp/build; exit 1; }; }
round() {
  build
  t -Dtest=ReminderJobTest && u=0 || u=1
  t -Dtest=ScenarioIT && i=0 || i=1
  printf '   %-46s unit: %-6s real MySQL: %s\n' "$1" "$(result $u)" "$(result $i)"
  grep -oE '[0-9]{2}-[a-z-]+\.yml: [^=]*==>' /tmp/log | sort -u | sed 's/ ==>//; s/^/      /' || true
  grep -oE 'Unknown column [^ ]+' /tmp/log | head -1 | sed 's/^/      /' || true
  back
}

mvn -q -B test-compile dependency:resolve-plugins > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }
mvn -q -B surefire:test -Dtest=ReminderJobTest > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }

echo "== one mistake at a time"
round 'no mistake'
grep -m1 'scenarios: ' /tmp/log | sed 's/^/   /'
sed -i 's/created_at <= ?/created_at < ?/' $store;                 round 'a limit is off by one: < instead of <='
sed -i '/NOT EXISTS/d' $store;                                     round 'the check for an earlier reminder is gone'
sed -i "s/o.status = 'UNPAID'/o.status <> 'PAID'/" $store;         round 'cancelled orders are not left out'
sed -i 's/o.created_at/o.create_at/' $store;                       round 'a typing mistake in a column name'

echo "== green, although nothing was checked"
mkdir /tmp/empty
build; t -Dtest=ScenarioIT -Dscenarios=/tmp/empty && i=0 || i=1;   echo "   empty folder, with a guard:       $(result $i)"
mkdir /tmp/pending /tmp/typo
cp src/test/resources/scenarios/04* /tmp/pending; cp src/test/resources/scenarios/0* /tmp/typo; sed -i 's/^status: pending/status: pendign/' /tmp/typo/04*
t -Dtest=ScenarioIT -Dscenarios=/tmp/pending && i=0 || i=1; echo "   all of them pending, with a guard: $(result $i)"
t -Dtest=ScenarioIT -Dscenarios=/tmp/typo && i=0 || i=1;    echo "   a status with a typing mistake:   $(result $i)"
sed -i '/no active scenario/d' $it
build; t -Dtest=ScenarioIT -Dscenarios=/tmp/empty -Dsurefire.failIfNoSpecifiedTests=false && i=0 || i=1
echo "   empty folder, no guard:           $(result $i)"
t -Dtest=ScenarioIT -Dscenarios=/tmp/pending && i=0 || i=1; echo "   all of them pending, no guard:    $(result $i)"; back
printf '  reminders: [A-9]\n  reminders: [A-1]\n' > /tmp/two
mkdir /tmp/dup; { sed '/reminders:/d' src/test/resources/scenarios/01-three-days.yml; cat /tmp/two; } > /tmp/dup/01.yml
build; t -Dtest=ScenarioIT -Dscenarios=/tmp/dup && i=0 || i=1;     echo "   a key written twice, with a guard: $(result $i)"
sed -i '/setAllowDuplicateKeys/d' $it
build; t -Dtest=ScenarioIT -Dscenarios=/tmp/dup && i=0 || i=1;     echo "   a key written twice, no guard:     $(result $i)"; back; build

echo "== two runs at the same time, on one MySQL server"
two() { # label
  for r in a b; do rm -rf /w$r; cp -r /w /w$r; done
  bad=0
  for n in 1 2 3; do
    for r in a b; do ( cd /w$r; mvn -q -B -o surefire:test -Dtest=ScenarioIT > /tmp/log$r 2>&1 && : > /tmp/ok$r || rm -f /tmp/ok$r ) & done; wait
    [ -e /tmp/oka ] && [ -e /tmp/okb ] || bad=$((bad + 1))
  done
  echo "   $1: $bad of 3 attempts failed"
}
two 'a database for each run'
[ $bad = 0 ] || { echo 'these should all pass'; cat /tmp/loga /tmp/logb | tail -30; exit 1; }
export DB_NAME=shared; two 'one shared database    '

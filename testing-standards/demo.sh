#!/bin/bash
# Runs inside the container. Every step states what it expects and stops when that is not what happened.
set -uo pipefail
row() { if [ -n "${3:-}" ]; then printf '  %-44s%-13s%s\n' "$@"; else printf '  %-44s%s\n' "$1" "$2"; fi; }
fail() { echo "NOT AS EXPECTED: $1"; exit 1; } >&2
tests() { mvn -o -B test -Dtest="$1" "${@:2}"; }
# "passes", or the names of the tests that failed, from Maven's report of one class
result() {
  local r=target/surefire-reports/TEST-demo.$1.xml
  [ -s "$r" ] || { echo 'did not run'; return; }
  perl -0ne 'my @f; while (/<testcase name="(\w+)"[^>]*[^\/]>(.*?)<\/testcase>/sg) { my ($n, $b) = ($1, $2); push @f, $n if $b =~ /<(failure|error)/ }
    print @f ? join(", ", sort @f) : "passes"' "$r"
}
# One mistake in a copy of the project: name, sed expression
mistake() {
  mkdir "/tmp/$1" && cp -r pom.xml src "/tmp/$1" && cd "/tmp/$1" || exit 1
  [ -z "$2" ] || { sed -i -E "$2" src/main/java/demo/App.java; cmp -s src/main/java/demo/App.java /app/src/main/java/demo/App.java && { echo 'nothing changed' >result; return; }; }
  tests 'AsWrittenTest,ChangedTest' >log 2>&1
  echo "$(result AsWrittenTest)|$(result ChangedTest)" >result
}

mistake none '' &
mistake transaction '/@Transactional  \/\/ create/d' &
mistake note 's/\(item, note\) values \(\?, \?\)"\)\.params\(item, note\)/(item) values (?)").param(item)/' &
mistake mail 's/"to " \+ e\.customer\(\)/"to " + e.id()/' &
mistake role '/@PreAuthorize\("/d' &
( cp -r /app /tmp/contexts; cd /tmp/contexts; for g in same own; do tests 'ContextsTest*' -Dgroups=$g >$g.log 2>&1; done ) &
wait

echo '== four mistakes, one at a time'
row '' 'as written' 'changed'
show() {
  IFS='|' read -r a b <"/tmp/$1/result"; row "$2" "$a" "$b"
  [ "$a|$b" = "$3" ] || { tail -30 "/tmp/$1/log"; fail "$3"; }
}
show none 'correct code' 'passes|passes'
show transaction 'create() lost its @Transactional' 'passes|mailsTheCustomer, savesWhatWasOrdered'
show note 'the note is not saved' 'passes|savesWhatWasOrdered'
show mail 'the mail goes to the wrong address' 'passes|mailsTheCustomer'
show role 'delete() lost its permission check' 'passes|othersMayNot'
sent=$(grep -h '^MAILS' /tmp/none/log | sort -u); row 'mails sent during the tests as written' "${sent#MAILS }"; [ "$sent" = 'MAILS 0' ] || fail 'no mail at all'

echo '== five test classes, how often does the application start?'
count() { grep -c 'CONTEXT STARTED' "/tmp/contexts/$1.log"; }
row 'all with the same settings' "$(count same)"; row 'each with a property or a mock of its own' "$(count own)"
[ "$(count same)$(count own)" = 15 ] || fail '1 and 5'

echo '== the tests use whatever database the settings name'
h2=$(find ~/.m2 -name 'h2-*.jar' | head -1); shared='jdbc:h2:file:/tmp/shared'
sql() { java -cp "$h2" org.h2.tools.Shell -url "$shared" -user sa -sql "$1"; }
sql "$(cat src/main/resources/schema.sql) insert into orders (item) values ('cup'), ('cup'), ('cup');" >/dev/null
tests OrderOneTest >/tmp/log 2>&1; a=$(result OrderOneTest); row 'readsOrderOne, an empty database' "$a"
SPRING_DATASOURCE_URL=$shared SPRING_DATASOURCE_USERNAME=sa tests OrderOneTest >/tmp/log 2>&1; b=$(result OrderOneTest); row 'readsOrderOne, the shared database' "$b"
[ "$a|$b" = 'readsOrderOne|passes' ] || fail 'fails, passes'
SPRING_DATASOURCE_URL=$shared SPRING_DATASOURCE_USERNAME=sa tests ChangedTest >/tmp/log 2>&1
[ "$?" -ne 0 ] || fail 'shared database was accepted'
guard='refusing to delete rows outside in-memory H2'
grep -qF "$guard" /tmp/log || fail 'expected the database guard'
row 'ChangedTest, the shared database' "$guard"
left=$(sql 'select count(*) as n from orders' | grep -oE '^[0-9]+' | head -1); row 'orders still there' "$left of 3"; [ "$left" = 3 ] || fail '3 orders'

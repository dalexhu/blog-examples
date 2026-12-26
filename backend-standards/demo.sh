#!/bin/bash
# Runs inside the container. Every step states what it expects and stops when that is not what happened.
set -uo pipefail
row() { printf '  %-50s%s\n' "$1" "$2"; }
fail() { echo "NOT AS EXPECTED: $1"; cat /tmp/out; exit 1; } >&2
run() { java -XX:TieredStopAtLevel=1 -cp "${classes:-target/classes}:lib/*" "demo.$1" "${@:2}" >/tmp/out 2>&1; }
has() { grep -qF -- "$1" /tmp/out || fail "expected: $1"; }

echo '== six mistakes, two global exception handlers'
run Errors; grep '^  ' /tmp/out
has 'metrics: 0 of 6'; has 'metrics: 6 of 6'; has '405  {'

echo '== the notification fails and the exception is caught'
run Transactions; grep '^  ' /tmp/out
[ "$(grep -oE 'saved: [01]' /tmp/out | tr -dc 01)" = 1011 ] || fail 'orders 1, 0, 1, 1'
has UnexpectedRollbackException

echo '== the same failure, a TimeoutException, in the log'
logged() { run Logs "$2"; row "$1" "$(grep -c ' ERROR ' /tmp/out) entries, names the exception: $(grep -q TimeoutException /tmp/out && echo yes || echo no), line number: $(grep -q 'Logs.java' /tmp/out && echo yes || echo no)"; }
logged 'log.error("... error={}", id, e.getMessage())' message; has 'error=null'
logged 'log.error("...", id, e)' exception; has 'at demo.Logs.save'
logged 'the same, logged again by the caller' both; [ "$(grep -c ' ERROR ' /tmp/out)" = 2 ] || fail 'two entries'

echo '== a user calls himself "ann<line break>... Login succeeded: name=admin"'
run Logs name; row 'plain text' "$(grep -c 'Login' /tmp/out) lines, the second: $(grep -oE 'Login succeeded.*' /tmp/out)"
[ "$(grep -c '^2026.*Login succeeded' /tmp/out)" = 1 ] || fail 'a forged line'
run Logs name --logging.structured.format.console=ecs; row 'JSON (logging.structured.format.console=ecs)' "$(grep -c 'Login' /tmp/out) line"
[ "$(grep -c Login /tmp/out)" = 1 ] || fail 'one line'

echo '== the application sets mail.host, the module has host, port and from'
got() { row "$1" "$(sed -n 's/^  [A-Z][a-z]*\[\(.*\)\]$/\1/p' /tmp/out)"; }
run Settings; got 'both have an application.yml'; has 'host=smtp.example.com, port=null, from=null'
cp -r target/classes /tmp/imported
sed -i '1i spring.config.import: classpath:mail-defaults.yml' /tmp/imported/application.yml
classes=/tmp/imported run Settings; got 'the application imports mail-defaults.yml'; has 'host=localhost, port=587'
run Settings --spring.profiles.active=strict --mail.from=a@example.com; got 'the default port is in the Java class'; has 'host=smtp.example.com, port=587'

echo '== a typing mistake and a missing value'
run Settings --mail.prot=25; got 'mail.prot=25'; has 'port=null'
strict() { run Settings --spring.profiles.active=strict "${@:2}" && fail 'it should not start'; row "$1" "does not start: $(grep -E 'Property:|Reason:' /tmp/out | sed 's/ *[A-Z][a-z]*: *//' | paste -sd ' ' -)"; }
strict 'mail.prot=25, unknown names are refused' --mail.from=a@example.com --mail.prot=25; has 'mail.prot'
strict 'no mail.from, with @NotBlank' ; has 'must not be blank'

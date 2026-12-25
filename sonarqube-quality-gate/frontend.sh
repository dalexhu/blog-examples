#!/bin/bash
# Runs inside the Node container: what the gate says after each change to the frontend.
set -eu
cp -r /src/frontend /w; cp /src/gate.mjs /w; cd /w
npm install -g --silent --no-audit --no-fund @sonar/scan@5.0.1 > /dev/null 2>&1

scan() { # label, version, more settings
  local label=$1 version=$2; shift 2
  if sonar-scanner-npm -Dsonar.projectKey=web -Dsonar.projectVersion="$version" -Dsonar.sources=src -Dsonar.tests=src \
      -Dsonar.test.inclusions='**/*.test.mjs' -Dsonar.exclusions='**/*.test.mjs' \
      -Dsonar.qualitygate.wait=true "$@" > /tmp/log 2>&1; then r=ok; else r=FAILED; fi
  printf 'web: %-48s %s\n' "$label" "$r"
  if [ $r = FAILED ] && ! grep -q 'QUALITY GATE STATUS: FAILED' /tmp/log; then tail -20 /tmp/log; exit 1; fi
  node gate.mjs web
}

scan 'the first scan, not one test' 1
cp later/initials.mjs src/
scan '6 new lines without a test' 2
cp later/shipping.mjs src/
scan '40 more without a test' 2
scan 'the same, without waiting for the gate' 2 -Dsonar.qualitygate.wait=false
cp later/shipping.test.mjs src/
node --test --experimental-test-coverage --test-reporter=lcov --test-reporter-destination=lcov.info 'src/*.test.mjs'
scan 'tested, but the path of the report is wrong' 2 -Dsonar.javascript.lcov.reportPaths=coverage/lcov.info
grep -iE 'WARN.*(lcov|coverage)' /tmp/log | sed -E 's/.*ScannerEngine: /        log: /' | head -2 || true
scan 'tested, and the report is found' 2 -Dsonar.javascript.lcov.reportPaths=lcov.info
echo 'export const same = (a) => a === a' >> src/initials.mjs
scan 'one line that compares a with a' 2 -Dsonar.javascript.lcov.reportPaths=lcov.info

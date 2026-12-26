#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
failed=0
for lab in frontend-standards backend-standards testing-standards release-standards pdf-report-layout; do
  echo "== $lab"
  if bash "$lab/run.sh"; then echo "PASS $lab"; else echo "FAIL $lab"; failed=1; fi
done
exit "$failed"

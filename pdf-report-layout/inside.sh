#!/bin/sh
# Runs inside the container: makes the PDFs, then reads them back.
set -eu
problems() { # title, PDF, number of problems expected
  echo "== $1"; python3 check.py "$2" data.csv > /tmp/out || true; cat /tmp/out
  tail -1 /tmp/out | grep -q " $3 problems" || { echo "NOT AS EXPECTED: $3 problems"; exit 1; } }

# Two repairs that break something else, both made from after.jrxml
sed 's/textAdjust="StretchHeight"/textAdjust="ScaleFont"/' after.jrxml > scaled.jrxml
sed 's/ stretchType="ContainerHeight"//' after.jrxml > uneven.jrxml
out=${OUT:-/tmp/pdf}; mkdir -p "$out"
java -cp '/app/classes:/app/lib/*' App data.csv "$out" before.jrxml after.jrxml scaled.jrxml uneven.jrxml

problems 'before.jrxml, as it is often written' "$out/before.pdf" 9
problems 'after.jrxml, following the rules' "$out/after.pdf" 0
problems 'after.jrxml, but long text shrinks to fit' "$out/scaled.pdf" 1
problems 'after.jrxml, but only the long cell grows' "$out/uneven.pdf" 1
echo '== 94.125 with two decimals'
java -cp /app/classes Round
echo "  JavaScript, toFixed(2)              $(node -p '(94.125).toFixed(2)')"
echo "  on the page above                   $(pdftotext -layout "$out/after.pdf" - | grep -A3 -B3 S-003 | grep -oE '94\.1[0-9]')"

# The same row count can conceal one missing sample and one duplicate.
mkdir -p "$out/duplicate"
sed 's/^S-002,/S-001,/' data.csv >/tmp/duplicate.csv
java -cp '/app/classes:/app/lib/*' App /tmp/duplicate.csv "$out/duplicate" after.jrxml
if python3 check.py "$out/duplicate/after.pdf" data.csv >/tmp/ids; then exit 1; fi
grep -F 'missing 1 x S-002; extra 1 x S-001' /tmp/ids

#!/bin/bash
# Lists pairs of jars that contain the same classes. Usage: find-duplicates.sh <directory>
# Exit 0: none, 1: some.
set -eu
cd "$1"
for j in *.jar; do
  jar tf "$j" | grep '\.class$' | grep -vE '^META-INF/|module-info' | sed "s|\$| $j|" || true
done | sort | awk '
  $1 == last { for (i = 1; i <= n; i++) pair[seen[i] " and " $2]++ }
  $1 != last { last = $1; n = 0 }
  { seen[++n] = $2 }
  END { for (p in pair) { print "  " pair[p] " classes are in both " p; bad = 1 } exit bad }'

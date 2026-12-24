#!/usr/bin/env bash
# A debounced call that outlives its component, and how it breaks the next test on a slow machine.
set -euo pipefail
cd "$(dirname "$0")"
docker run --rm -i -v "$PWD/lookup.test.js:/src/lookup.test.js:ro" node:24-alpine sh -eu <<'IN'
mkdir /w && cd /w && cp /src/lookup.test.js . && echo '{"private":true,"type":"module"}' > package.json
npm i -s vue@3.5.48 @vue/test-utils@2.6.0 @vueuse/core@15.1.0 lodash-es@4.18.1 vitest@5.1.2 happy-dom@21.0.4
export NO_COLOR=1
t() { npx vitest run --environment happy-dom --reporter=verbose 2>&1 | grep -E '^ +[✓×]|after unmount$|Tests ' | sed -E 's/ [0-9]+ms$//; s/lookup.test.js > //' ; }
echo "== fast machine"; t
echo "== slow machine: test B takes 120 ms longer"; SLOW=120 t
IN

#!/bin/sh
# Tests the update notice, built for a site below /shop/. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /work node:22-alpine sh -euc '
  cp -R /src/package.json /src/index.html /src/vite.config.js /src/src /src/update-check.test.js .
  npm install --silent --no-audit --no-fund
  npx vite build --logLevel error --base=/shop/ --ssr src/update-check.js --outDir built
  BUILT=./$(ls built/update-check.*) node --test --test-reporter=spec update-check.test.js'

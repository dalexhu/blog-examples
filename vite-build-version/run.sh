#!/usr/bin/env bash
# Builds the same source twice, with version 41 and version 42, and counts the .js files that got
# a new name. Everything happens in a container; nothing is written to this directory.
set -euo pipefail
cd "$(dirname "$0")"
docker run --rm -i -v "$PWD:/src:ro" -w /work node:22-alpine sh -eu <<'IN'
cp -R /src/package.json /src/index.html /src/vite.config.js /src/src .
npm install --silent --no-audit --no-fund
build() { VERSION_IN=$1 APP_VERSION=$2 npx vite build --logLevel error --outDir "out/$1-$2"; }
for mode in code html; do
  build $mode 41; build $mode 42
  total=$(ls out/$mode-42/assets | wc -l); renamed=0
  for f in out/$mode-42/assets/*; do [ -e "out/$mode-41/assets/${f##*/}" ] || renamed=$((renamed + 1)); done
  echo "version in the $mode: $renamed of $total files have a new name"
done
echo; echo "why, a page that did not change:"; cat out/code-41/assets/orders-*.js out/code-42/assets/orders-*.js
echo; echo "version in the html:"; grep app-version out/html-42/index.html; cat out/html-42/version.json; echo
IN

#!/bin/sh
# What OpenSpec checks and what it does not. Needs only Docker.
set -eu
cd "$(dirname "$0")"
for version in 1.3.1 2.4.2; do
  docker run --rm -v "$PWD/demo.sh:/demo.sh:ro" node:24-alpine sh -euc '
    apk add --quiet --no-progress git
    npm install --silent --global --no-audit --no-fund "@fission-ai/openspec@$1"
    echo "######## OpenSpec $(openspec --version)"
    sh /demo.sh' sh "$version"
done

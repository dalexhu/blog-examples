#!/bin/sh
# An SSH command is cancelled. Is the work on the server cancelled too? Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" alpine:3.22 sh -euc '
  apk add -q --no-progress bash openssh util-linux-misc procps-ng coreutils >/dev/null
  bash /src/demo.sh'

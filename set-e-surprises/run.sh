#!/bin/sh
# When set -e stops a script and when it doesn't. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" bash:5.2 bash /src/demo.sh

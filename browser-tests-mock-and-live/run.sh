#!/bin/sh
# Browser tests with a mocked and with a real backend. Needs only Docker (the browser image is large).
set -eu
cd "$(dirname "$0")"
docker run --rm --ipc=host -v "$PWD:/src:ro" mcr.microsoft.com/playwright:v1.66.1-noble bash /src/demo.sh

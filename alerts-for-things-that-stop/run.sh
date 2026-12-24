#!/bin/sh
# Check and test the rules with promtool, in a throwaway container without network.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-prom/prometheus:v3.5.0}"
promtool() {
  docker run --rm --network none --name "zlab-mon-promtool-$$" \
    -v "$PWD:/w:ro" -w /w --entrypoint promtool "$IMAGE" "$@"
}
promtool check rules rules.yml
promtool test rules tests.yml

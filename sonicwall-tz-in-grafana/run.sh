#!/bin/sh
# Test the alert rules, start the stand-in firewall and the collectors, check the result, remove everything.
set -eu
cd "$(dirname "$0")"
trap 'docker compose down --volumes --rmi local >/dev/null 2>&1' EXIT
docker run --rm --name zlab-fw-promtool -v "$PWD:/w:ro" -w /w --entrypoint promtool prom/prometheus:v3.5.0 test rules rules-test.yml
docker compose up --detach --build --quiet-pull
docker compose exec -T firewall python3 /demo.py

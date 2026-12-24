#!/bin/sh
# Start Mailpit, run the test against it, remove everything again.
set -eu
cd "$(dirname "$0")"
trap 'docker compose down --volumes >/dev/null 2>&1' EXIT
docker compose up --detach --wait mailpit
docker compose run --rm test

#!/usr/bin/env bash
# Issue, call, rotate and revoke API credentials in three ways, side by side.
set -euo pipefail
cd "$(dirname "$0")"

cleanup() { docker compose down --volumes --remove-orphans --rmi local >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup

docker compose up --build --detach --quiet-pull

echo "Waiting for Keycloak ..."
ready='import urllib.request as u, os; u.urlopen("http://localhost:8000/health", timeout=2); u.urlopen(os.environ["ISSUER"], timeout=2)'
for attempt in $(seq 1 60); do
  if docker compose exec -T api python -c "$ready" 2>/dev/null; then break; fi
  if [ "$attempt" = 60 ]; then docker compose logs --tail 30; exit 1; fi
  sleep 1
done

docker compose exec -T api python demo.py
docker compose kill keycloak >/dev/null 2>&1
docker compose exec -T api python demo.py provider-down

echo
echo "All results as expected."

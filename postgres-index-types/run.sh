#!/bin/sh
# One table, four kinds of index: how many pages does each query read? Needs only Docker.
set -eu
cd "$(dirname "$0")"
name=index-types-$$
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine \
  -c autovacuum=off -c jit=off -c max_parallel_workers_per_gather=0 -c max_parallel_maintenance_workers=0 -c shared_buffers=512MB -c max_wal_size=4GB -c full_page_writes=off >/dev/null
until docker exec "$name" psql -h 127.0.0.1 -U postgres -c 'SELECT 1' >/dev/null 2>&1; do sleep 0.3; done
docker exec -i "$name" psql -h 127.0.0.1 -U postgres -qAt -F ' ' -v ON_ERROR_STOP=1 < demo.sql

#!/bin/sh
# A history of changed fields, written by the application or by a trigger. Needs only Docker.
set -eu
cd "$(dirname "$0")"
name=history-demo-$$
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" -e POSTGRES_HOST_AUTH_METHOD=trust postgres:17-alpine >/dev/null
until docker exec "$name" psql -h 127.0.0.1 -U postgres -c 'SELECT 1' >/dev/null 2>&1; do sleep 0.3; done
docker exec -i "$name" psql -h 127.0.0.1 -U postgres -qAt -F ' | ' -v ON_ERROR_STOP=1 < demo.sql

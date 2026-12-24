#!/usr/bin/env bash
# The same sysbench 1.0.20 with two versions of the MariaDB client library,
# against a MySQL server that has TLS switched off. Needs only Docker.
set -euo pipefail
net=zlab-sysbench-$$
cleanup() { docker rm -fv $net-db >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker network create $net >/dev/null
docker run -d --name $net-db --network $net --network-alias db -e MYSQL_ROOT_PASSWORD=demo-only -e MYSQL_DATABASE=sbtest \
  mysql:8.4 --tls-version='' --mysql-native-password=ON >/dev/null
for i in $(seq 60); do docker logs $net-db 2>&1 | grep -q 'port: 3306' && break; sleep 1; done
docker exec $net-db mysql -uroot -pdemo-only -e \
  "create user sb identified with mysql_native_password by 'demo-only'; grant all on sbtest.* to sb" 2>/dev/null
for image in alpine:3.22 alpine:3.25; do
  docker run --rm -i --network $net $image sh -eu <<'IN'
apk add -q sysbench >/dev/null 2>&1 || apk add -q --repository=https://dl-cdn.alpinelinux.org/alpine/edge/testing sysbench >/dev/null
echo "== $(sysbench --version), $(apk list -I 2>/dev/null | grep -oE '^mariadb-connector-c-[0-9.]+')"
args="oltp_read_write --mysql-host=db --mysql-user=sb --mysql-password=demo-only --tables=1 --table-size=5"
t() { printf '   %-46s' "$1"; shift; "$@" 2>&1 | grep -oE 'error [0-9]+: .*|Inserting.*' | head -1; MARIADB_TLS_DISABLE_PEER_VERIFICATION=1 sysbench $args cleanup >/dev/null 2>&1; }
t "no option" sysbench $args prepare
t "--mysql-ssl=off" sysbench $args --mysql-ssl=off prepare
t "MARIADB_TLS_DISABLE_PEER_VERIFICATION=1" env MARIADB_TLS_DISABLE_PEER_VERIFICATION=1 sysbench $args prepare
IN
done

#!/bin/sh
# Integration tests against a real MySQL that is thrown away afterwards. Needs only Docker.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-maven:3.9-eclipse-temurin-21}"
n=it-real-mysql-$$
trap 'docker rm -fv $n > /dev/null 2>&1 || true; docker network rm $n > /dev/null 2>&1 || true' EXIT
docker network create $n > /dev/null
docker run -d --name $n --network $n --tmpfs /var/lib/mysql -e MYSQL_ROOT_PASSWORD=test mysql:8.4 --disable-log-bin > /dev/null
docker run --rm -i --network $n -e MYSQL_PWD=test mysql:8.4 sh -c "until mysql -h $n -uroot -e 'SELECT 1' > /dev/null 2>&1; do sleep 0.5; done"
docker run --rm --network $n -e DB_HOST=$n -v "$PWD:/src:ro" "$IMAGE" sh /src/demo.sh

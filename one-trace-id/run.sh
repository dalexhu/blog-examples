#!/bin/sh
# One id from nginx through the threads of the application to the user. Needs only Docker.
set -eu
cd "$(dirname "$0")"
name=trace-demo-$$
trap 'docker rm -f "$name-app" "$name-nginx" >/dev/null 2>&1 || true; docker network rm "$name" >/dev/null 2>&1 || true' EXIT
docker network create "$name" >/dev/null
echo "building (the first run downloads the libraries)"
docker run -d --name "$name-app" --network "$name" --network-alias app -v "$PWD:/src:ro" "${MAVEN:-maven:3.9-eclipse-temurin-21}" sh -c '
  cp -r /src /w && cd /w && { mvn -q -B package > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }; }
  exec java -XX:TieredStopAtLevel=1 -jar target/app.jar' >/dev/null
n=0
until docker exec "$name-app" curl -sf http://localhost:8080/ready >/dev/null 2>&1; do
  n=$((n + 1)); [ $n -lt 240 ] && [ "$(docker inspect -f '{{.State.Running}}' "$name-app")" = true ] || { docker logs "$name-app"; exit 1; }
  sleep 0.5
done
docker run -d --name "$name-nginx" --network "$name" --network-alias web -v "$PWD/nginx.conf:/etc/nginx/conf.d/default.conf:ro" nginx:1.30-alpine >/dev/null
call() { docker exec "$name-app" curl -s "$@"; }
until call -f -o /dev/null http://web/ready; do sleep 0.3; done

echo '== one failing request, seen from three places'
call -i http://web/orders/7 > "${TMPDIR:-/tmp}/$name"
id=$(tr -d '\r' < "${TMPDIR:-/tmp}/$name" | sed -n 's/^X-Trace-Id: //Ip')
{ echo "the user:   $(tail -1 "${TMPDIR:-/tmp}/$name")"; rm "${TMPDIR:-/tmp}/$name"
  sleep 0.5
  echo "nginx:      $(docker logs "$name-nginx" 2>/dev/null | grep "$id")"
  docker logs "$name-app" 2>&1 | grep "$id" | sed 's/^/the server: /'; } | sed "s/$id/<id>/g"
echo '== the rest happens inside the application'
call http://localhost:8080/tests
echo '== the client sends its own id straight to the application'
for v in 'mobile-2f9c1e0a' '1] payment accepted [x'; do
  printf '%-26s%s\n' "$v" "$(call -o /dev/null -D - -H "X-Request-Id: $v" http://localhost:8080/ready | tr -d '\r' | sed -n 's/^X-Trace-Id: //Ip' | sed "s/^[0-9a-f]\{32\}$/a new id/")"
done

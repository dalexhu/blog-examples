#!/bin/sh
# A quality gate for a frontend and a backend, on a SonarQube that is thrown away afterwards. Needs only Docker.
set -eu
cd "$(dirname "$0")"
n=quality-gate-$$
trap 'docker rm -fv $n > /dev/null 2>&1 || true; docker network rm $n > /dev/null 2>&1 || true' EXIT
docker network create $n > /dev/null
docker run -d --name $n --network $n -e SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true sonarqube:26.12.0.136340-community > /dev/null
SONAR_TOKEN=$(docker run --rm --network $n -e "HOST=http://$n:9000" -v "$PWD:/src:ro" node:24-slim node /src/token.mjs)
export SONAR_TOKEN
scan() { docker run --rm --network $n -e SONAR_TOKEN -e "SONAR_HOST_URL=http://$n:9000" -v "$PWD:/src:ro" "$1" bash "/src/$2"; }
scan maven:3.9-eclipse-temurin-21 backend.sh & backend=$!
scan node:24-slim frontend.sh
wait $backend

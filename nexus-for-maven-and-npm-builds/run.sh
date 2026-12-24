#!/usr/bin/env bash
# What a caching proxy in front of Maven Central and npmjs does for a build, and what it does not. See README.md.
set -euo pipefail
cd "$(dirname "$0")"
ROUNDS=${ROUNDS:-3}
. ./lib.sh

mvn_build='cp -r /src/maven /w && cd /w && timed mvn -B package'
npm_build='cp -r /src/npm /w && cd /w && timed npm ci --no-audit --no-fund && printf " " && timed npm run build'
row() { printf '%-46s %8s   %8s %8s\n' "$1" "$2" $3; }

say "Seconds per build"
row "" "mvn" "npm-ci vite"
direct() { row "no proxy, empty local cache" \
  "$(client "$P-out" "$MAVEN" "$mvn_build")" "$(client "$P-out" "$NODE" "$npm_build")"; }
nexus() { row "$1" \
  "$(client "$P-in" "$MAVEN" "$mvn_build" "${via_mvn[@]}")" "$(client "$P-in" "$NODE" "$npm_build" "${via_npm[@]}")"; }
local_cache() { row "$1" \
  "$(client "$P-in" "$MAVEN" "$mvn_build" "${via_mvn[@]}" -e MAVEN_OPTS=-Dmaven.repo.local=/cache -v "$P-m2:/cache")" \
  "$(client "$P-in" "$NODE" "$npm_build" "${via_npm[@]}" -v "$P-npm:/root/.npm")"; }

nexus "empty Nexus, empty local cache"
local_cache "(filling the local cache)"
for _ in $(seq "$ROUNDS"); do
  direct
  nexus "filled Nexus, empty local cache"
  local_cache "filled local cache"
done

# A container that only holds a network with 100 ms of extra delay; the builds below share it.
docker run -d --name "$P-slow" --network "$P-out" --cap-add NET_ADMIN alpine:3.22 \
  sh -c 'apk add -q iproute2-tc && tc qdisc add dev eth0 root netem delay 100ms && touch /ready && exec sleep 3600' >/dev/null
for _ in $(seq 30); do docker exec "$P-slow" test -f /ready 2>/dev/null && break; sleep 1; done
docker exec "$P-slow" test -f /ready || { echo "could not add the delay"; docker logs "$P-slow"; exit 1; }
for _ in $(seq "$ROUNDS"); do
  row "no proxy, internet 100 ms further away" \
    "$(client "container:$P-slow" "$MAVEN" "$mvn_build")" "$(client "container:$P-slow" "$NODE" "$npm_build")"
done
docker rm -f "$P-slow" >/dev/null

say "Cached on disk by Nexus"
docker exec "$NEXUS" du -sh /nexus-data/blobs | cut -f1

say "Upstream cut off: Nexus can no longer reach the internet"
docker network disconnect "$P-out" "$NEXUS"
nexus "same builds, empty local cache"
echo 'a package nobody asked for before:'
client "$P-in" "$NODE" 'mkdir /w && cd /w && npm install left-pad --no-audit --no-fund --fetch-retries=0 2>&1 | grep -m2 "npm error" || echo installed' "${via_npm[@]}"

say "Nexus itself stopped"
docker stop -t 30 "$NEXUS" >/dev/null
local_cache "filled local cache"
printf 'empty local cache, mvn: '
client "$P-in" "$MAVEN" 'cp -r /src/maven /w && cd /w && mvn -B -q package 2>&1 | grep -m1 -oE "Could not transfer artifact [^ ]+|Non-resolvable parent POM" || echo built' "${via_mvn[@]}"

#!/usr/bin/env bash
# A plain container registry in a build pipeline: tags and digests, rollback, shared layer cache,
# deleting and really freeing disk, and what happens when the registry is down. See README.md.
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=${IMAGE:-registry:3}
PORT=${PORT:-15000}

P=zlab-build
REG=$P-registry
IN=$REG:5000            # the registry as the builder sees it
H=127.0.0.1:$PORT       # the registry as this machine sees it
WORK=$(mktemp -d)
MANIFESTS='application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json'

cleanup() {
  docker rm -f "$REG" "$P-app" >/dev/null 2>&1 || true
  docker buildx rm "$P-builder" >/dev/null 2>&1 || true
  docker images --format '{{.Repository}} {{.ID}}' | awk -v r="$H/app" '$1 == r {print $2}' | sort -u |
    xargs docker rmi -f >/dev/null 2>&1 || true
  docker volume rm "$P-registry" >/dev/null 2>&1 || true
  docker network rm "$P-reg" >/dev/null 2>&1 || true
}
trap 'cleanup; rm -rf "$WORK"' EXIT
trap 'exit 130' INT TERM
cleanup

say() { printf '\n== %s\n' "$*"; }
now() { perl -MTime::HiRes=time -e 'printf "%.1f", time'; }
since() { perl -e 'printf "%.1f s", $ARGV[1]-$ARGV[0]' "$1" "$(now)"; }
short() { printf '%.19s' "$1"; }

start_registry() {
  docker start "$REG" >/dev/null 2>&1 || docker run -d --name "$REG" --network "$P-reg" -p "$H:5000" \
    -e REGISTRY_STORAGE_DELETE_ENABLED=true -e OTEL_TRACES_EXPORTER=none -v "$P-registry:/var/lib/registry" "$IMAGE" >/dev/null
  for _ in $(seq 30); do curl -fs "http://$H/v2/" >/dev/null && return; sleep 1; done
  echo "the registry did not start"; docker logs "$REG" | tail; exit 1
}
disk() { docker run --rm -v "$P-registry:/r:ro" alpine:3.22 du -sm /r | awk '{print $1 " MB"}'; }

# A new builder has an empty cache, like a second build machine.
new_builder() {
  docker buildx rm "$P-builder" >/dev/null 2>&1 || true
  printf '[registry."%s"]\n  http = true\n' "$IN" > "$WORK/buildkitd.toml"
  docker buildx create --name "$P-builder" --driver docker-container --driver-opt "network=$P-reg" \
    --buildkitd-config "$WORK/buildkitd.toml" --bootstrap >/dev/null 2>&1
}
# build <version> [buildx options]: both architectures, pushed
build() {
  local version=$1; shift
  rm -rf "$WORK/app"; cp -r app "$WORK/app"; echo "$version" > "$WORK/app/version.txt"
  docker buildx build --builder "$P-builder" --platform linux/amd64,linux/arm64 --provenance=false \
    --push "$@" "$WORK/app" > "$WORK/build.log" 2>&1 || { tail -20 "$WORK/build.log"; exit 1; }
}
digest() { curl -fsI -H "Accept: $MANIFESTS" "http://$H/v2/app/manifests/$1" | tr -d '\r' | awk 'tolower($1)=="docker-content-digest:"{print $2}'; }

docker network create "$P-reg" >/dev/null
start_registry
new_builder

say "1. Build once, two tags"
t=$(now); build v1 -t "$IN/app:test-0001" -t "$IN/app:test-latest"
echo "build and push: $(since "$t")"
V1=$(digest test-0001)
echo "test-0001    $(short "$V1")"
echo "test-latest  $(short "$(digest test-latest)")"
# Promoting is one more name for the same bytes: fetch the manifest, store it under another tag.
curl -fs -H "Accept: $MANIFESTS" -D "$WORK/head" "http://$H/v2/app/manifests/$V1" -o "$WORK/manifest"
type=$(tr -d '\r' < "$WORK/head" | awk 'tolower($1)=="content-type:"{print $2}')
curl -fs -o /dev/null -X PUT -H "Content-Type: $type" --data-binary "@$WORK/manifest" "http://$H/v2/app/manifests/prod-0001"
echo "prod-0001    $(short "$(digest prod-0001)")   <- not rebuilt"

say "2. A tag that moves"
run() { docker run --rm -q "$@"; }
echo "node with test-latest:            $(run "$H/app:test-latest")"
build v2 -t "$IN/app:test-0002" -t "$IN/app:test-latest"
V2=$(digest test-0002)
echo "v2 pushed, test-latest is now     $(short "$(digest test-latest)")"
echo "same node, same tag:              $(run "$H/app:test-latest")   <- already had an image with that name"
echo "a node that pulls:                $(run --pull always "$H/app:test-latest")"
echo "any node, by the digest of v1:    $(run "$H/app@$V1")"

say "3. Rollback"
t=$(now); out=$(run "$H/app@$V1"); echo "runs $out again after $(since "$t"), nothing built"

say "4. Layer cache on a second build machine (only version.txt changed)"
new_builder; t=$(now); build v3 -t "$IN/app:test-0003" --cache-to "type=registry,ref=$IN/app-cache:min"
echo "empty builder, no cache:          $(since "$t")"
build v3 -t "$IN/app:test-0003" --cache-to "type=registry,ref=$IN/app-cache:max,mode=max"
new_builder; t=$(now); build v4 -t "$IN/app:test-0004" --cache-from "type=registry,ref=$IN/app-cache:min"
echo "empty builder, cache mode=min:    $(since "$t")"
new_builder; t=$(now); build v5 -t "$IN/app:test-0005" --cache-from "type=registry,ref=$IN/app-cache:max"
echo "empty builder, cache mode=max:    $(since "$t")"

say "5. Deleting is not freeing"
docker buildx rm "$P-builder" >/dev/null 2>&1
echo "disk before:                      $(disk)"
docker run -d --name "$P-app" "$H/app@$V2" sleep 600 >/dev/null
for tag in test-0002 test-0003 test-0004 test-latest; do
  curl -s -o /dev/null -X DELETE "http://$H/v2/app/manifests/$tag" -w "delete tag $tag: HTTP %{http_code}\n"
done
echo "tags left: $(curl -fs "http://$H/v2/app/tags/list")"
echo "disk after deleting the tags:     $(disk)"
gc() {
  docker stop "$REG" >/dev/null           # nobody may push while it runs
  local config=/etc/distribution/config.yml
  case $IMAGE in registry:2*) config=/etc/docker/registry/config.yml ;; esac
  docker run --rm -e OTEL_TRACES_EXPORTER=none -v "$P-registry:/var/lib/registry" "$IMAGE" garbage-collect "$@" "$config" >"$WORK/gc.log" 2>&1 ||
    { tail "$WORK/gc.log"; exit 1; }
  start_registry
}
gc; echo "after garbage-collect:            $(disk)"
gc --delete-untagged; echo "... with --delete-untagged:       $(disk)"
echo "container on v2 still running:    $(docker exec "$P-app" cat /app/version.txt)"
docker rm -f "$P-app" >/dev/null
docker images --digests --format '{{.Repository}} {{.Digest}} {{.ID}}' | awk -v r="$H/app" -v d="$V2" '$1 == r && $2 == d {print $3}' | xargs docker rmi -f >/dev/null 2>&1 || true
printf 'v2 on a node without the image:   '; (run "$H/app@$V2" 2>&1 || true) | grep -oiE '^v2$|not found|unknown blob' | head -1
printf 'v5, not deleted, both platforms:  '
for a in amd64 arm64; do docker pull -q --platform "linux/$a" "$H/app:test-0005" >/dev/null 2>&1 && printf '%s ok  ' "$a" || printf '%s BROKEN  ' "$a"; done; echo
curl -s -o /dev/null -X DELETE "http://$H/v2/app/manifests/$V1"
echo "v1 deleted by digest, tags left:  $(curl -fs "http://$H/v2/app/tags/list")   <- both names went"

say "6. Registry down"
docker pull -q "$H/app:test-0005" >/dev/null 2>&1 || { echo "skipped, the image did not survive step 5"; exit 0; }
docker stop "$REG" >/dev/null
echo "image already on the node:        $(run "$H/app:test-0005")"
printf 'same, with pull policy "always":  '; (run --pull always "$H/app:test-0005" 2>&1 || true) | grep -oE '^v5$|connection refused' | head -1

# Shared by run.sh and traps.sh: starts a throwaway Nexus with an npm proxy, and removes everything at the end.
# Nothing is published on a host port.

IMAGE=${IMAGE:-sonatype/nexus3:3.76.1}
MAVEN=${MAVEN:-maven:3.9-eclipse-temurin-21}
NODE=${NODE:-node:22-alpine}

P=zlab-build
NEXUS=$P-nexus
API=http://$NEXUS:8081/service/rest/v1

cleanup() {
  docker rm -f "$P-client" "$P-slow" "$NEXUS" >/dev/null 2>&1 || true
  docker volume rm "$P-m2" "$P-npm" >/dev/null 2>&1 || true
  docker network rm "$P-in" "$P-out" >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'exit 130' INT TERM
cleanup

say() { printf '\n== %s\n' "$*"; }

# Two networks: "out" reaches the internet, "in" does not. Builds that go through Nexus run on "in",
# so a dependency that arrives there can only have come through Nexus.
docker network create "$P-out" >/dev/null
docker network create --internal "$P-in" >/dev/null

say "Starting Nexus ($IMAGE)"
docker run -d --name "$NEXUS" --network "$P-out" --memory 3g \
  -e NEXUS_SECURITY_RANDOMPASSWORD=false \
  -e INSTALL4J_ADD_VM_PARAMS="-Xms1g -Xmx1g -XX:MaxDirectMemorySize=1g -Djava.util.prefs.userRoot=/nexus-data/javaprefs" \
  "$IMAGE" >/dev/null
docker network connect "$P-in" "$NEXUS"

# client <network> <image> <shell command> [docker options]: one fresh container, so an empty local cache
# unless a cache volume is passed in. The project is copied, the checkout stays clean.
client() {
  local net=$1 image=$2 cmd=$3; shift 3
  docker run --rm --name "$P-client" --network "$net" -v "$PWD:/src:ro" "$@" "$image" sh -c "
    timed() { s=\$(cut -d' ' -f1 /proc/uptime); \"\$@\" >/tmp/log 2>&1 || { tail -5 /tmp/log; exit 1; }
              e=\$(cut -d' ' -f1 /proc/uptime); awk \"BEGIN{printf \\\"%.1f\\\", \$e-\$s}\"; }
    $cmd"
}
rest() { # method path [json]
  client "$P-in" "$MAVEN" "curl -s -o /dev/null -w '%{http_code}' -u admin:admin123 -X $1 -H 'Content-Type: ${4:-application/json}' ${3:+-d '$3'} $API$2"
}

for _ in $(seq 90); do
  [ "$(rest GET /status/writable)" = 200 ] && break
  sleep 3
done
[ "$(rest GET /status/writable)" = 200 ] || { echo "Nexus did not start"; docker logs "$NEXUS" | tail -20; exit 1; }

# From 3.77 on (Community Edition) Nexus stores nothing until its licence agreement is accepted.
eula=$(client "$P-in" "$MAVEN" "curl -s -u admin:admin123 $API/system/eula")
case $eula in
  *'"accepted" : false'*|*'"accepted":false'*)
    if [ "${NEXUS_ACCEPT_EULA:-no}" != yes ]; then
      echo "This image needs the Sonatype licence agreement. Read it (https://help.sonatype.com/en/ce-onboarding.html),"
      echo "then run again with NEXUS_ACCEPT_EULA=yes, or use the default image."
      exit 1
    fi
    accepted=$(printf '%s' "$eula" | sed -E 's/"accepted" ?: ?false/"accepted": true/' | tr -d '\n')
    printf 'licence agreement: HTTP %s\n' "$(rest POST /system/eula "$accepted")" ;;
esac

store='"online":true,"storage":{"blobStoreName":"default","strictContentTypeValidation":true'
http='"negativeCache":{"enabled":true,"timeToLive":1440},"httpClient":{"blocked":false,"autoBlock":true}'
echo "anonymous read  $(rest PUT  /security/anonymous '{"enabled":true,"userId":"anonymous","realmName":"NexusAuthorizingRealm"}')"
echo "npm-proxy       $(rest POST /repositories/npm/proxy  "{\"name\":\"npm-proxy\",$store},\"proxy\":{\"remoteUrl\":\"https://registry.npmjs.org\",\"contentMaxAge\":1440,\"metadataMaxAge\":1440},$http}")"
echo "npm-hosted      $(rest POST /repositories/npm/hosted "{\"name\":\"npm-hosted\",$store,\"writePolicy\":\"ALLOW_ONCE\"}}")"
echo "npm-group       $(rest POST /repositories/npm/group  "{\"name\":\"npm-group\",$store},\"group\":{\"memberNames\":[\"npm-hosted\",\"npm-proxy\"]}}")"
# maven-central, maven-releases, maven-snapshots and the group maven-public exist out of the box.

via_mvn=(-v "$PWD/config/settings.xml:/root/.m2/settings.xml:ro")
via_npm=(-v "$PWD/config/npmrc:/root/.npmrc:ro")

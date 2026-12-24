#!/usr/bin/env bash
# Four ways a build gets around the proxy, or gets the wrong package from it. See README.md.
set -euo pipefail
cd "$(dirname "$0")"
. ./lib.sh

quiet='--no-audit --no-fund --fetch-retries=0'

say "1. A project's own .npmrc wins over the user's"
client "$P-in" "$NODE" '
  mkdir /w && cd /w && npm init -y >/dev/null
  echo "user only:     $(npm config get registry)"
  echo "registry=https://registry.npmjs.org/" > .npmrc
  echo "with project:  $(npm config get registry)"
  echo "command line:  $(npm config get registry --registry=http://'"$NEXUS"':8081/repository/npm-group/)"' "${via_npm[@]}"

say "2. The lockfile remembers where a package came from"
client "$P-in" "$NODE" "
  mkdir /w && cd /w && npm init -y >/dev/null && npm install left-pad@1.3.0 $quiet >/dev/null
  echo \"written through Nexus: \$(grep -o 'http[^\\\"]*left-pad[^\\\"]*' package-lock.json)\"
  cp package.json package-lock.json /cache/" "${via_npm[@]}" -v "$P-npm:/cache"
for how in npmjs always; do
  printf 'a machine without Nexus, replace-registry-host=%s: ' "$how"
  client "$P-out" "$NODE" "
    mkdir /w && cd /w && cp /cache/package*.json . && sed -i 's/$NEXUS/nexus.invalid/' package-lock.json
    npm ci $quiet --replace-registry-host=$how 2>&1 | grep -m1 -E 'npm error code|added'" -v "$P-npm:/cache"
done
printf 'the lockfile in npm/ says registry.npmjs.org, yet installs on a network with no internet: '
client "$P-in" "$NODE" "cp -r /src/npm /w && cd /w && npm ci $quiet 2>&1 | grep -m1 added" "${via_npm[@]}"

say "3. A <repository> in the pom, on a network with no internet"
extra='<repositories><repository><id>extra</id><url>https://build.shibboleth.net/maven/releases/</url></repository></repositories>
<dependencies><dependency><groupId>org.opensaml</groupId><artifactId>opensaml-core-api</artifactId><version>5.1.3</version></dependency></dependencies>'
for mirror in '*' central; do
  printf 'mirrorOf %-8s ' "$mirror"
  client "$P-in" "$MAVEN" "mkdir /w && cd /w && sed 's/<mirrorOf>.*</<mirrorOf>$mirror</' /root/.m2/settings.xml > /tmp/s.xml
    echo '<project><modelVersion>4.0.0</modelVersion><groupId>e</groupId><artifactId>e</artifactId><version>1</version>$extra</project>' > pom.xml
    mvn -B -s /tmp/s.xml dependency:resolve 2>&1 | grep -m1 -oE 'Could not (find|transfer) artifact org.opensaml[^ ]* (in|from/to) [a-z]+ [^ ]+' || echo resolved" "${via_mvn[@]}"
done

say "4. Our own 'ms' 2.0.99 is in npm-hosted; npmjs has a public one up to 2.1.3"
client "$P-in" "$NODE" "
  mkdir /w && cd /w && printf '{\"name\":\"ms\",\"version\":\"2.0.99\",\"description\":\"ours\"}' > package.json
  npm publish --registry=http://$NEXUS:8081/repository/npm-hosted/ --//$NEXUS:8081/repository/npm-hosted/:_auth=\$(printf admin:admin123 | base64) >/tmp/log 2>&1 || tail -5 /tmp/log"
ask() {
  client "$P-in" "$NODE" "
    got() { rm -rf /x && mkdir /x && cd /x && npm init -y >/dev/null
      npm install \"ms@\$1\" $quiet >/tmp/log 2>&1 || { grep -m1 -oE 'E[A-Z0-9]{3,}' /tmp/log; return; }
      node -p 'const p=require(\"./node_modules/ms/package.json\"); p.version + (p.description===\"ours\" ? \" ours\" : \" PUBLIC\")'; }
    printf '%-24s >=2.0.0: %-14s ^2.0.99: %-14s ^2.1.0: %s\n' '$1' \"\$(got '>=2.0.0')\" \"\$(got '^2.0.99')\" \"\$(got '^2.1.0')\"" "${via_npm[@]}"
}
fresh() { [ "$(rest POST /repositories/npm-group/invalidate-cache)" = 204 ] || echo "cache not cleared"; }
members() {
  local code; code=$(rest PUT /repositories/npm/group/npm-group "{\"name\":\"npm-group\",$store},\"group\":{\"memberNames\":[$1]}}")
  [ "$code" = 204 ] || echo "changing the group failed: $code"
  fresh
}
ask "hosted before proxy"
members '"npm-proxy","npm-hosted"'
ask "proxy before hosted"
rest POST /routing-rules '{"name":"ours","description":"never ask npmjs for our names","mode":"BLOCK","matchers":["^/ms(/.*)?$"]}' >/dev/null
rest PUT /repositories/npm/proxy/npm-proxy "{\"name\":\"npm-proxy\",$store},\"proxy\":{\"remoteUrl\":\"https://registry.npmjs.org\",\"contentMaxAge\":1440,\"metadataMaxAge\":1440},$http,\"routingRule\":\"ours\"}" >/dev/null
fresh
ask "proxy first, but blocked"

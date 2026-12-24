#!/bin/sh
# Recreate a container behind nginx so that its address changes, and see which configuration notices.
set -eu
cd "$(dirname "$0")"
P="zlab-stale-ip-$$"; IMAGE="${IMAGE:-nginx:1.30-alpine}"; OLD="${OLD:-nginx:1.24}"
cleanup() { docker rm -f "$P-fixed" "$P-dynamic" "$P-app" "$P-other" >/dev/null 2>&1 || true; docker network rm "$P" >/dev/null 2>&1 || true; }
trap cleanup EXIT
run() { docker run -d --name "$P-$1" --hostname "$1" --network "$P" --network-alias "$1" -v "$PWD/$2:/etc/nginx/conf.d/default.conf:ro" "$IMAGE" >/dev/null; }
address() { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$P-$1"; }
get() { docker exec "$P-$1" curl -s -m 5 -w '%{http_code}' "http://127.0.0.1:$2" | awk '/^</ || /^$/ {next} {printf "%s ", $0} END {print ""}'; }
# Every nginx worker keeps its own answers, so one request is not enough: send 60 and count.
count() { docker exec "$P-$1" sh -c "seq 60 | xargs -P 30 -I{} curl -s -m 5 -w '%{http_code}\\n' http://127.0.0.1:$2" | awk '/^app|^other/ {n[$1]++} /^5/ {n["error"]++} END {for (k in n) printf "%s x%d  ", k, n[k]; print ""}'; }
show() {
  echo "   name in proxy_pass       $(get fixed 81/)"
  echo "   variable, same file      $(get fixed 82/)"
  echo "   variable, valid=5s       $(get dynamic 81/)"
  echo "   variable, no valid=      $(count dynamic 82/)"
  echo "   upstream with resolve    $(get dynamic 83/)"
}

docker network create "$P" >/dev/null
run app app.conf; run fixed fixed.conf; run dynamic dynamic.conf; sleep 1
echo "== before"; show

echo "== app is recreated, and another container now has its old address"
was=$(address app)
docker rm -f "$P-app" >/dev/null; run other app.conf; run app app.conf; sleep 6
[ "$(address other)" = "$was" ] && [ "$(address app)" != "$was" ] || { echo "the addresses did not change as planned: run again"; exit 1; }
show

echo "== the other container is gone: nobody answers at the old address"
docker rm -f "$P-other" >/dev/null; sleep 1; show
echo "   error log: $(docker logs "$P-fixed" 2>&1 | grep -m1 -oE '(connect\(\) failed|upstream timed out).*connecting to upstream' || echo nothing)"

echo "== nginx reloads"
docker exec "$P-fixed" nginx -s reload 2>/dev/null; docker exec "$P-dynamic" nginx -s reload 2>/dev/null; sleep 1; show

echo "== removing a prefix from list?page=2, with a variable"
echo "   proxy_pass \$app/;    $(get dynamic '81/wrong/list?page=2')"
echo "   rewrite ... break;   $(get dynamic '81/rewrite/list?page=2')"

echo "== app does not exist when nginx starts"
docker rm -f "$P-app" >/dev/null
for c in fixed dynamic; do
  if out=$(docker exec "$P-$c" nginx -t 2>&1); then echo "   $c.conf: starts"; else echo "   $c.conf: $(echo "$out" | grep -m1 -oE 'host not found.*"app"')"; fi
done

echo "== resolve on $OLD"
echo 'upstream a { zone a 64k; server app:80 resolve; }' | docker run --rm -i "$OLD" sh -c 'cat > /etc/nginx/conf.d/default.conf; nginx -t 2>&1' | grep -m1 -oE 'invalid parameter "resolve"' | sed 's/^/   /'

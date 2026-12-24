#!/bin/sh
# Issue and renew certificates against Pebble, the small test server from
# Let's Encrypt. Nothing leaves this machine. Needs only Docker.
set -eu
cd "$(dirname "$0")"
N=le-demo-$$
CERTBOT=certbot/certbot:v5.12.1
clean() { docker rm -f $N-ca $N-dns $N-web >/dev/null 2>&1 || true; docker volume rm $N-le $N-www >/dev/null 2>&1 || true; docker network rm $N >/dev/null 2>&1 || true; }
trap clean EXIT
docker network create $N >/dev/null
docker volume create $N-le >/dev/null; docker volume create $N-www >/dev/null

# a web server for shop.test, first with a self-signed certificate
docker run -d --name $N-web --network $N --network-alias shop.test --network-alias www.shop.test \
  -v $N-le:/etc/letsencrypt -v $N-www:/www nginx:1.29-alpine sh -c '
  apk add -q openssl
  mkdir -p /tls && openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=self-signed -keyout /tls/k.pem -out /tls/c.pem 2>/dev/null
  cat > /etc/nginx/conf.d/default.conf <<C
server { listen 80; location /.well-known/acme-challenge/ { root /www; } location / { return 301 https://\$host\$request_uri; } }
server { listen 443 ssl; ssl_certificate /tls/c.pem; ssl_certificate_key /tls/k.pem; }
C
  exec nginx -g "daemon off;"' >/dev/null
docker run -d --name $N-dns --network $N ghcr.io/letsencrypt/pebble-challtestsrv:2.10.3 -defaultIPv6 "" \
  -defaultIPv4 "$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $N-web)" >/dev/null
DNS=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' $N-dns)
cat > /tmp/$N.json <<C
{"pebble":{"listenAddress":"0.0.0.0:14000","managementListenAddress":"0.0.0.0:15000",
"certificate":"test/certs/localhost/cert.pem","privateKey":"test/certs/localhost/key.pem",
"httpPort":80,"tlsPort":443,"ocspResponderURL":"","externalAccountBindingRequired":false,
"profiles":{"default":{"description":"64 days","validityPeriod":5529600},"shortlived":{"description":"6 days","validityPeriod":518400}}}}
C
docker create --name $N-ca --network $N -e PEBBLE_VA_NOSLEEP=1 -e PEBBLE_WFE_NONCEREJECT=0 ghcr.io/letsencrypt/pebble:2.10.3 \
  -config /c.json -dnsserver "$DNS:8053" >/dev/null
docker cp -q /tmp/$N.json $N-ca:/c.json; rm /tmp/$N.json
docker start $N-ca >/dev/null

certbot() {
  docker run --rm --network $N -v $N-le:/etc/letsencrypt -v $N-www:/www -v "$PWD/dns-hook.sh:/dns-hook.sh:ro" -e DNS="$N-dns" $CERTBOT "$@" \
    --server https://$N-ca:14000/dir --no-verify-ssl 2>&1 | grep -vE 'InsecureRequest|warnings.warn|Saving debug|^ *$|^- - ' || true
}
serial() { docker exec $N-web sh -c "$1 | openssl x509 -noout -serial" | cut -c8-17; }
onwire() { serial 'echo | openssl s_client -connect localhost:443 -servername shop.test 2>/dev/null'; }
ondisk() { serial 'cat /etc/letsencrypt/live/shop.test/fullchain.pem'; }
i=0; until docker exec $N-web sh -c 'openssl version && nc -z '$N'-ca 14000' >/dev/null 2>&1; do i=$((i+1)); [ $i -lt 40 ]; sleep 0.5; done

echo "== HTTP-01: put a file on the web server"
certbot certonly -n --agree-tos --register-unsafely-without-email --webroot -w /www -d shop.test -d www.shop.test | grep -iE 'success|fail|error' || true
docker exec $N-web sh -c 'openssl x509 -in /etc/letsencrypt/live/shop.test/cert.pem -noout -ext subjectAltName | tail -1'

echo "== HTTP-01 for a wildcard"
certbot certonly -n --webroot -w /www -d '*.shop.test' | grep -m1 'does not support'

echo "== DNS-01 for a wildcard"
certbot certonly -n --manual --preferred-challenges dns --manual-auth-hook /dns-hook.sh -d '*.shop.test' --cert-name wild | grep -iE 'success|fail|error' || true
docker exec $N-web sh -c 'openssl x509 -in /etc/letsencrypt/live/wild/cert.pem -noout -ext subjectAltName | tail -1'

echo "== the web server uses the new certificate"
docker exec $N-web sh -c 'sed -i "s#/tls/c.pem#/etc/letsencrypt/live/shop.test/fullchain.pem#; s#/tls/k.pem#/etc/letsencrypt/live/shop.test/privkey.pem#" /etc/nginx/conf.d/default.conf && nginx -s reload' 2>/dev/null
sleep 1; echo "   on disk $(ondisk), served $(onwire)"

echo "== renew, when nothing is due"
certbot renew --no-random-sleep-on-renew | grep -iE 'success|no renew' || true

echo "== renew for real"
certbot renew --no-random-sleep-on-renew --force-renewal --cert-name shop.test | grep -iE 'success|fail' || true
sleep 1; echo "   on disk $(ondisk), served $(onwire)"
echo "== after nginx -s reload"
docker exec $N-web nginx -s reload 2>/dev/null; sleep 1; echo "   on disk $(ondisk), served $(onwire)"

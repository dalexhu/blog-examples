#!/usr/bin/env bash
# How many k3s servers can stop? Two servers against three, with embedded etcd.
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=rancher/k3s:v1.36.4-k3s1
NET=zlab-k3s-quorum
TOKEN=example-only-not-a-secret

cleanup() {
  docker rm -fv zlab-k3s-s1 zlab-k3s-s2 zlab-k3s-s3 >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

server() {   # server <number> <extra k3s flags...>
  local n=$1; shift
  docker run -d --init --privileged --name "zlab-k3s-s$n" --hostname "s$n" --network "$NET" \
    --tmpfs /run --tmpfs /var/run -e K3S_TOKEN="$TOKEN" \
    -v "$PWD/node.sh:/node.sh:ro" --entrypoint sh "$IMAGE" /node.sh server \
    --tls-san "zlab-k3s-s$n" --disable=traefik,servicelb,metrics-server,local-storage "$@" >/dev/null
}
k() { docker exec zlab-k3s-s1 timeout 12 kubectl "$@"; }

wait_ready() {   # wait_ready <number of nodes>
  for _ in $(seq 60); do
    [ "$(k get nodes --no-headers 2>/dev/null | grep -c ' Ready ' || true)" = "$1" ] && return 0
    sleep 3
  done
  echo "nodes did not become ready"; docker exec zlab-k3s-s1 tail -20 /var/log/k3s.log; exit 1
}

report() {   # can the API still save a change, and does the running pod still answer?
  local api=NO app=NO
  k create configmap "t$RANDOM$RANDOM" >/dev/null 2>&1 && api=yes
  docker exec zlab-k3s-s1 wget -q -T 5 -O /dev/null http://127.0.0.1:30080/ 2>/dev/null && app=yes
  printf '%-34s  API accepts changes: %-3s  running pod answers: %s\n' "$1" "$api" "$app"
}

docker network create "$NET" >/dev/null
echo "starting two servers..."
server 1 --cluster-init
wait_ready 1
server 2 --server https://zlab-k3s-s1:6443
wait_ready 2

k create deployment web --image=nginx:alpine >/dev/null
k patch deployment web -p '{"spec":{"template":{"spec":{"nodeName":"s1"}}}}' >/dev/null
k create service nodeport web --tcp=80:80 --node-port=30080 >/dev/null
k rollout status deployment/web --timeout=10s >/dev/null 2>&1 || true
for _ in $(seq 30); do
  docker exec zlab-k3s-s1 wget -q -T 2 -O /dev/null http://127.0.0.1:30080/ 2>/dev/null && break
  sleep 2
done

report "2 servers, all running"
docker stop -t 5 zlab-k3s-s2 >/dev/null; sleep 20
report "2 servers, 1 stopped"

docker start zlab-k3s-s2 >/dev/null
wait_ready 2
echo "adding a third server..."
server 3 --server https://zlab-k3s-s1:6443
wait_ready 3

report "3 servers, all running"
docker stop -t 5 zlab-k3s-s3 >/dev/null; sleep 20
report "3 servers, 1 stopped"
docker stop -t 5 zlab-k3s-s2 >/dev/null; sleep 20
report "3 servers, 2 stopped"

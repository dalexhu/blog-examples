#!/usr/bin/env bash
# What happens to a local volume and to an NFS volume when a node is lost, and when NFS is lost.
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=rancher/k3s:v1.36.4-k3s1
NET=zlab-k3s-storage
VOL=zlab-k3s-export
TOKEN=example-only-not-a-secret

cleanup() {
  docker exec zlab-k3s-w1 iptables -F OUTPUT >/dev/null 2>&1 || true   # NFS must answer, or unmounting hangs
  docker rm -fv zlab-k3s-w1 zlab-k3s-w2 zlab-k3s-server >/dev/null 2>&1 || true
  docker rm -fv zlab-k3s-nfs >/dev/null 2>&1 || true
  docker volume rm "$VOL" >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

ip()   { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"; }
k()    { docker exec -i zlab-k3s-server kubectl "$@"; }
pods() { k get pods -o wide --no-headers | awk '{print "  " $1, $3, "on", $(NF-2)}' | sort; }
nfs_tail() { docker exec zlab-k3s-nfs tail -n "$1" /export/log; }

docker network create "$NET" >/dev/null
docker volume create "$VOL" >/dev/null

echo "== start: one NFS server, one k3s server, two workers"
docker run -d --privileged --name zlab-k3s-nfs --network "$NET" -v "$VOL:/export" alpine:3 sh -c '
  apk add -q nfs-utils && mount -t nfsd nfsd /proc/fs/nfsd
  echo 10 > /proc/fs/nfsd/nfsv4leasetime; echo 10 > /proc/fs/nfsd/nfsv4gracetime
  echo "/export *(rw,fsid=0,no_subtree_check,no_root_squash,insecure)" > /etc/exports
  exportfs -ar; rpc.nfsd -N 3 -V 4 4; exec rpc.mountd -N 3 -F' >/dev/null

node() {   # node <name> <server|agent> <flags...>
  local name=$1; shift
  docker run -d --privileged --name "zlab-k3s-$name" --hostname "$name" --network "$NET" \
    --tmpfs /run --tmpfs /var/run -e K3S_TOKEN="$TOKEN" "$IMAGE" "$@" >/dev/null
}
node server server --tls-san zlab-k3s-server --disable=traefik,servicelb,metrics-server
for w in w1 w2; do node "$w" agent --server https://zlab-k3s-server:6443; done
for _ in $(seq 60); do
  [ "$(k get nodes --no-headers 2>/dev/null | grep -c ' Ready ' || true)" = 3 ] && break; sleep 2
done

k cordon w2 >/dev/null                                      # both programs start on w1
sed "s/NFS_IP/$(ip zlab-k3s-nfs)/g" workloads.yaml | k apply -f - >/dev/null
k rollout status deployment/on-local --timeout=80s >/dev/null
k rollout status deployment/on-nfs --timeout=80s >/dev/null
k uncordon w2 >/dev/null
pods

echo "== the size in a claim: 10Mi asked for, 50 MB written to the local volume"
k exec deploy/on-local -- sh -c 'dd if=/dev/zero of=/data/big bs=1M count=50 2>/dev/null; ls -lh /data/big | awk "{print \"  \" \$5}"; rm /data/big'

echo "== the NFS server cannot be reached for 15 seconds"
docker exec zlab-k3s-w1 iptables -I OUTPUT -d "$(ip zlab-k3s-nfs)" -j DROP; sleep 15
docker exec zlab-k3s-w1 iptables -D OUTPUT -d "$(ip zlab-k3s-nfs)" -j DROP; sleep 25
nfs_tail 100 | awk 'NR>1 && $1-last>gap {gap=$1-last} {last=$1} END {print "  longest gap between two writes: " gap " s"}'
k get pods -l app=on-nfs --no-headers | awk '{print "  pod: " $3 ", restarts " $4}'

echo "== w1 loses the cluster network, but keeps running and still reaches NFS"
start=$(date +%s)
docker exec zlab-k3s-w1 iptables -I OUTPUT -d "$(ip zlab-k3s-server)" -j DROP
docker exec zlab-k3s-w1 iptables -I INPUT  -s "$(ip zlab-k3s-server)" -j DROP
for _ in $(seq 60); do
  k get pods -l app=on-nfs -o wide --no-headers | grep -q ' Running .* w2 ' && break; sleep 2
done
echo "  the NFS program runs on w2 after $(( $(date +%s) - start )) s"
sleep 8
pods
k get events --field-selector reason=FailedScheduling -o jsonpath='{.items[-1:].message}' | cut -c1-200 | sed 's/^/  why: /'; echo
echo "  who wrote to the NFS file in the last lines:"
nfs_tail 10 | awk '{print "   ", $2}' | sort | uniq -c

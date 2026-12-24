#!/usr/bin/env bash
# Two nginx + keepalived nodes share one address. Break things, measure the gap.
# ./run.sh                 everything
# ./run.sh clean crash     only the named scenarios
set -euo pipefail
cd "$(dirname "$0")"

IMAGE=zlab-vip-node NET=zlab-vip-net A=zlab-vip-a B=zlab-vip-b C=zlab-vip-client

cleanup() {
  docker rm -fv $A $B $C >/dev/null 2>&1 || true
  docker network rm $NET >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

node() {   # node <name> <hostname> <address>
  docker run -d --init --name "$1" --hostname "$2" --network $NET --ip "$3" \
    --cap-add NET_ADMIN --cap-add NET_RAW --sysctl net.ipv4.ip_forward=0 "${@:4}" >/dev/null
}
vrrp() { docker exec -d "$1" /start-vrrp.sh "${@:2}"; }
now() { docker exec $C date +%s.%N; }
report() { printf '%-42s ' "$1"; docker exec $C python3 /watch.py report "$T"; }
holds() { docker exec "$1" ip -4 -o addr show eth0 2>/dev/null | grep -q '192.0.2.100/' && echo yes || echo no; }

wait_for() {   # wait_for <node> : until this node holds the address and answers
  for _ in $(seq 60); do
    [ "$(holds "$1")" = yes ] && docker exec $C curl -fs -m 1 -o /dev/null http://192.0.2.100/ && sleep 1 && return 0
    sleep 0.3
  done
  echo "$1 did not get the address"; docker exec "$1" tail -20 /var/log/keepalived.log; exit 1
}

fresh() {   # fresh <weight> <preempt|nopreempt> <alive|deep> : new nodes, a holds the address
  docker rm -fv $A $B >/dev/null 2>&1 || true
  node $A a 192.0.2.11 $IMAGE
  node $B b 192.0.2.12 $IMAGE
  sleep 1
  vrrp $A 110 "$@"; sleep 0.3
  vrrp $B 100 "$@"
  wait_for $A
}

clean() {     # keepalived stopped cleanly, then started again
  for mode in preempt nopreempt; do
    fresh 0 $mode alive
    T=$(now); docker exec $A killall keepalived; sleep 3
    report "keepalived stopped cleanly ($mode)"
    T=$(now); vrrp $A 110 0 $mode alive; sleep 7
    report "  started again ($mode)"
  done
}
crash() {     # nginx dies, the machine and keepalived live
  fresh 0 preempt alive
  T=$(now); docker exec $A killall -9 nginx; sleep 7
  report "nginx killed, failed check = FAULT"
  fresh -20 preempt alive
  T=$(now); docker exec $A killall -9 nginx; sleep 9
  report "nginx killed, failed check = priority -20"
  fresh -20 nopreempt alive
  T=$(now); docker exec $A killall -9 nginx; sleep 9
  report "nginx killed, priority -20 AND nopreempt"
}
planned() {   # move the address away on purpose, nginx keeps running
  fresh -20 preempt alive
  T=$(now); docker exec $A touch /tmp/maintenance; sleep 8
  report "maintenance switch, priority -20"
}
cutoff() {    # the node disappears from the network
  fresh 0 preempt alive
  T=$(now); docker network disconnect -f $NET $A; sleep 6
  report "node cut off from the network"
}
deep() {      # a check that depends on the shared backend
  fresh 0 preempt deep
  T=$(now); docker exec $C touch /tmp/backend-down; sleep 6
  report "backend down, check goes through to it"
  docker exec $C rm /tmp/backend-down
}
split() {     # b stops hearing a: a firewall on b drops protocol 112
  fresh 0 preempt alive
  T=$(now)
  docker exec $B nft 'add table inet demo; add chain inet demo in { type filter hook input priority 0; }; add rule inet demo in ip protocol 112 drop'
  sleep 7
  report "split brain"
  echo "  a holds the address: $(holds $A), b holds the address: $(holds $B)"
  echo "  different MAC addresses answering for it: $(docker exec $C arping -c 3 -I eth0 192.0.2.100 | grep -oE '\[[0-9A-Fa-f:]{17}\]' | sort -u | wc -l | tr -d ' ')"
}
open() {      # connections that are already open during a switch
  fresh 0 preempt alive
  docker exec $C python3 /connections.py & sleep 2
  docker exec $A killall keepalived
  wait $!
}

docker build -q -t $IMAGE . >/dev/null
docker network create --subnet 192.0.2.0/24 $NET >/dev/null
node $C client 192.0.2.20 $IMAGE python3 /watch.py
for s in ${*:-clean crash planned cutoff deep split open}; do $s; done

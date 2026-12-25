#!/bin/sh
# Updating and rebooting three servers behind a load balancer, while orders keep coming in. Needs only Docker.
# Each scenario has its own five containers, so they run at the same time.
set -eu
cd "$(dirname "$0")"; SELF=./$(basename "$0")
ALL="restart all one rolling lost service"
IMG=zlab-roll-node

scenario() {
  s=$1; P=zlab-roll-$s
  cleanup() { docker rm -fv $P-ctl $P-lb $P-web1 $P-web2 $P-web3 >/dev/null 2>&1 || true; docker network rm $P >/dev/null 2>&1 || true; }
  trap cleanup EXIT
  cleanup
  # Fixed addresses, so that a restart can't move them. 198.51.100.0/24 is reserved for documentation.
  i=0; for x in $ALL; do [ $x = $s ] && break; i=$((i + 16)); done
  docker network create --subnet 198.51.100.$i/28 $P >/dev/null
  for n in web1 web2 web3 lb ctl; do
    i=$((i + 1)); docker run -d --name $P-$n --hostname $n --network $P --ip 198.51.100.$((i + 1)) --network-alias $n --restart always $IMG >/dev/null
  done
  docker cp -q play $P-ctl:/play
  on() { n=$1; shift; docker exec $P-$n sh -c "$*"; }
  play() { rc=0; docker exec -w /play $P-ctl ansible-playbook "$@" > "$T/$s.log" 2>&1 || rc=$?
           grep -E '^web[0-9] +:' "$T/$s.log" | sed -E 's/ +:/:/; s/ +unreachable=0//; s/ +(skipped|rescued|ignored)=[0-9]+//g; s/ +/ /g; s/ $//; s/^/  /'
           [ $rc = 0 ] || echo "  stopped at: $(grep -E '^TASK' "$T/$s.log" | tail -1 | sed -E 's/TASK \[(.*)\].*/\1/')"; }
  versions() { for n in ${*:-web1 web2 web3}; do
    if [ "$(docker inspect -f '{{.State.Running}}' $P-$n)" = true ]; then
      v=$(on $n 'curl -s -m 2 http://127.0.0.1:8080/ | cut -d" " -f2')
      echo "  $n: installed $(on $n cat /usr/share/zlab-app/version), running ${v:-nothing}"
    else echo "  $n: off"; fi; done; }
  balancer() { echo "  load balancer: $(on lb "grep -o 'web[0-9]:8080.*;' /etc/nginx/nginx.conf" | sed 's/:8080//; s/;//' | paste -sd, - | sed 's/,/, /g')"; }
  orders() { docker exec $P-ctl python3 /node/client.py > "$T/$s.orders" & c=$!; sleep 1; play "$@"; sleep 1; docker exec $P-ctl touch /tmp/stop; wait $c; echo "  $(cat "$T/$s.orders")"; }
  # Wait until all three answer.
  for n in web1 web2 web3; do on $n 'for i in $(seq 60); do curl -sf http://127.0.0.1:8080/ >/dev/null && exit 0; sleep 0.5; done; exit 1'; done
  case $s in
    restart) echo "== Upgraded, but not restarted"
      on web1 'apt-get -qq update 2>/dev/null && apt-get -qq -y dist-upgrade >/dev/null 2>&1'
      versions web1; echo "  /run/reboot-required exists: $(on web1 'test -e /run/reboot-required && echo yes || echo no')" ;;
    all) echo "== All three at once"; orders simple.yml -e batch=3 ;;
    one) echo "== One at a time, nothing else"; orders simple.yml -e batch=1 ;;
    rolling) echo "== One at a time: out of the load balancer, updated, checked, back in"
      orders rolling.yml; versions; balancer
      echo "  run again:"; play rolling.yml ;;
    lost) echo "== web2 does not come back from its reboot"
      docker update --restart no $P-web2 >/dev/null
      orders rolling.yml -e reboot_timeout=8; versions; balancer
      echo "  run again, web2 still off:"; play rolling.yml
      docker update --restart always $P-web2 >/dev/null; docker start $P-web2 >/dev/null; sleep 6
      echo "  web2 repaired, run again (first version of the playbook):"; play rolling-first-try.yml; balancer
      echo "  the corrected version:"; play rolling.yml; versions; balancer ;;
    service) echo "== web2 comes back, but its service was never enabled"
      on web2 'rm /etc/app-enabled'
      orders rolling.yml; versions; balancer ;;
  esac
}

if [ "${1:-}" = --one ]; then T=$3; scenario "$2"; exit; fi
docker build -q -t $IMG . >/dev/null
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
for s in ${*:-$ALL}; do sh "$SELF" --one $s "$T" > "$T/$s.txt" 2>&1 & done
wait
for s in ${*:-$ALL}; do cat "$T/$s.txt"; echo; done

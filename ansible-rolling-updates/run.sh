#!/bin/sh
# Updating and rebooting three servers behind a load balancer, while orders keep coming in. Needs only Docker.
# Each scenario has its own five containers, so they run at the same time.
set -eu
cd "$(dirname "$0")"; SELF=./$(basename "$0")
ALL="restart all one rolling lost service quiet"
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
           at=; [ $rc = 0 ] || { at=$(grep -E '^TASK' "$T/$s.log" | tail -1 | sed -E 's/TASK \[(.*)\].*/\1/'); echo "  stopped at: $at"; }; }
  # The demo knows what should happen. Anything else ends this scenario, and the script, with an error.
  is() { [ "$2" = "$3" ] || { echo "  UNEXPECTED $1: \"$2\" instead of \"$3\""; tail -20 "$T/$s.log" 2>/dev/null; exit 1; }; }
  runs() { on $1 'curl -s -m 2 http://127.0.0.1:8080/ | cut -d" " -f2'; }
  versions() { for n in ${*:-web1 web2 web3}; do
    if [ "$(docker inspect -f '{{.State.Running}}' $P-$n)" = true ]; then
      v=$(on $n 'curl -s -m 2 http://127.0.0.1:8080/ | cut -d" " -f2')
      echo "  $n: installed $(on $n cat /usr/share/zlab-app/version), running ${v:-nothing}"
    else echo "  $n: off"; fi; done; }
  balancer() { echo "  load balancer: $(on lb "grep -o 'web[0-9]:8080.*;' /etc/nginx/nginx.conf" | sed 's/:8080//; s/;//' | paste -sd, - | sed 's/,/, /g')"; }
  # The file is one thing, the running nginx another, so ask it.
  answers() { on lb 'for i in $(seq 30); do curl -s -m 2 http://127.0.0.1/ | cut -d" " -f1; done | sort -u' | paste -sd, - | sed 's/,/, /g'; }
  orders() { docker exec $P-ctl python3 /node/client.py > "$T/$s.orders" & c=$!; sleep 1; play "$@"; sleep 1; docker exec $P-ctl touch /tmp/stop; wait $c; echo "  $(cat "$T/$s.orders")"; lost=$(sed -E 's/.*, ([0-9]+) failed.*/\1/' "$T/$s.orders"); }
  # Wait until all three answer.
  for n in web1 web2 web3; do on $n 'for i in $(seq 60); do curl -sf http://127.0.0.1:8080/ >/dev/null && exit 0; sleep 0.5; done; exit 1'; done
  case $s in
    restart) echo "== Upgraded, but not restarted"
      on web1 'apt-get -qq update 2>/dev/null && apt-get -qq -y dist-upgrade >/dev/null 2>&1'
      is version "$(runs web1)" 1.0; versions web1; echo "  /run/reboot-required exists: $(on web1 'test -e /run/reboot-required && echo yes || echo no')" ;;
    all) echo "== All three at once"; orders simple.yml -e batch=3; is end "$at" "" ;;
    one) echo "== One at a time, nothing else"; orders simple.yml -e batch=1; is end "$at" "" ;;
    rolling) echo "== One at a time: out of the load balancer, updated, checked, back in"
      orders rolling.yml; is end "$at" ""; is lost "$lost" 0; versions; balancer
      is answers "$(answers)" "web1, web2, web3"
      echo "  run again:"; play rolling.yml; is end "$at" "" ;;
    lost) echo "== web2 does not come back from its reboot"
      docker update --restart no $P-web2 >/dev/null
      orders rolling.yml -e reboot_timeout=8; is end "$at" Rebooted; is lost "$lost" 0; versions; balancer
      echo "  run again, web2 still off:"; play rolling.yml; is end "$at" "The service answers"
      docker update --restart always $P-web2 >/dev/null; docker start $P-web2 >/dev/null; sleep 6
      echo "  web2 repaired, run again (first version of the playbook):"; play rolling-first-try.yml; is end "$at" ""; balancer
      is answers "$(answers)" "web1, web3"
      echo "  the corrected version:"; play rolling.yml; is end "$at" ""; versions; balancer
      is answers "$(answers)" "web1, web2, web3" ;;
    service) echo "== web2 comes back, but its service was never enabled"
      on web2 'rm /etc/app-enabled'
      orders rolling.yml; is end "$at" "The service answers again"; is lost "$lost" 0; versions; balancer ;;
    quiet) echo "== web1 can't reach its package source"
      on web1 mv /repo /repo.away
      echo "  first version of the playbook:"; play rolling-first-try.yml; is end "$at" ""; versions; is version "$(runs web1)" 1.0
      echo "  the corrected version:"; play rolling.yml; is end "$at" "Package lists are fresh"
      on web1 mv /repo.away /repo
      echo "  source repaired, run again:"; play rolling.yml; is end "$at" ""; versions web1; is version "$(runs web1)" 1.1
      echo "== An earlier run stopped after changing the file, before the reload"
      on lb "sed -i 's/web3:8080;/web3:8080 down;/' /etc/nginx/nginx.conf; nginx -s reload 2>/dev/null; sleep 1; sed -i 's/web3:8080 down;/web3:8080;/' /etc/nginx/nginx.conf"
      balancer; a=$(answers); echo "  answers come from: $a"; is answers "$a" "web1, web2"
      echo "  run again:"; play rolling.yml; is end "$at" ""; a=$(answers); echo "  answers come from: $a"; is answers "$a" "web1, web2, web3" ;;
    *) echo "unknown: $s, use $ALL"; exit 2 ;;
  esac
}

if [ "${1:-}" = --one ]; then T=$3; scenario "$2"; exit; fi
docker build -q -t $IMG . >/dev/null
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pids=; for s in ${*:-$ALL}; do sh "$SELF" --one $s "$T" > "$T/$s.txt" 2>&1 & pids="$pids $!"; done
# A plain "wait" would forget how each of them ended.
bad=0; for p in $pids; do wait $p || bad=1; done
for s in ${*:-$ALL}; do cat "$T/$s.txt"; echo; done
[ $bad = 0 ] || echo "At least one scenario did not go as expected." >&2
exit $bad

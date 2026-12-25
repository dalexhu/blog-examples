#!/bin/sh
# What Ansible does for a few servers. Needs only Docker.
set -eu
cd "$(dirname "$0")"
P=zlab-ans; NODES="web1 web2 web3"
cleanup() { docker rm -fv $P-ctl $P-web1 $P-web2 $P-web3 >/dev/null 2>&1 || true; docker network rm $P-net >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup
docker build -q -t $P-node . >/dev/null
docker network create $P-net >/dev/null
start() { docker run -d --name $P-$n --hostname $n --network $P-net --network-alias $n $P-node >/dev/null; }
for n in $NODES ctl; do n=$n start; done
docker cp -q play $P-ctl:/play
ctl() { docker exec -w /play $P-ctl "$@"; }
on() { n=$1; shift; docker exec $P-$n sh -c "$*"; }
ctl ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519
key=$(ctl cat /root/.ssh/id_ed25519.pub)
letin() { on $1 "umask 077; echo '$key' > /root/.ssh/authorized_keys"; }
for n in $NODES; do letin $n; done

ctl ansible web -m ping >/dev/null 2>&1 || { echo "The servers can't be reached over SSH." >&2; exit 1; }

title() { printf '\n== %s\n' "$*"; }
play() { ctl ansible-playbook "$@" 2>&1 || true; }
recap() { grep -E '^web[0-9] +:' | sed -E 's/ +:/:/; s/ +unreachable=0//; s/ +(skipped|rescued|ignored)=[0-9]+//g; s/ +/ /g; s/ $//' || true; }
pages() { for n in $NODES; do printf '  %s: %s\n' $n "$(on $n 'curl -s -w "(%{http_code})" http://127.0.0.1/ | tr "\n" " "')"; done; }

title "A script that appends, run twice"
for i in 1 2; do on web1 'echo "vm.swappiness=10" >> /etc/by-script.conf'; done
echo "  lines in the file: $(on web1 'wc -l < /etc/by-script.conf')"

title "The playbook, first run"
play site.yml | recap
title "The playbook, second run"
play site.yml | recap

title "Someone edits web2 by hand; --check --diff finds it"
on web2 "sed -i 's/keepalive_timeout 65/keepalive_timeout 5/' /etc/nginx/nginx.conf"
play site.yml --check --diff | grep -E '^[-+] |^web' | sed -E 's/ +unreachable=.*//; s/ +:/:/; s/  +/ /g'
echo "  on web2, still: $(on web2 'grep -o "keepalive_timeout [0-9]*" /etc/nginx/nginx.conf')"
play site.yml | recap
echo "  on web2, now:   $(on web2 'grep -o "keepalive_timeout [0-9]*" /etc/nginx/nginx.conf')"

title "A daily check needs more than the exit code"
on web2 "sed -i 's/keepalive_timeout 65/keepalive_timeout 5/' /etc/nginx/nginx.conf"
rc=0; ctl ansible-playbook site.yml --check >/dev/null 2>&1 || rc=$?
echo "  web2 is different again, and --check exits with $rc"
rc=0; ctl sh drift.sh || rc=$?
echo "  drift.sh exits with $rc"
play site.yml >/dev/null
rc=0; ctl sh drift.sh || rc=$?
echo "  put right, drift.sh exits with $rc"

title "A difference on purpose: host_vars/web3.yml"
ctl sh -c 'mkdir -p host_vars; printf "# Behind an old proxy that closes idle connections after 30 s\nkeepalive: 25\n" > host_vars/web3.yml'
play site.yml | recap
for n in $NODES; do echo "  $n: $(on $n 'grep -o "keepalive_timeout [0-9]*" /etc/nginx/nginx.conf')"; done
rc=0; ctl sh drift.sh || rc=$?
echo "  drift.sh exits with $rc"

title "A configuration with a syntax error never reaches the server"
play release.yml -e keepalive=sixty | grep -E '^fatal|^web' | grep -oE '^fatal: \[web[0-9]\]|failed to validate' | paste -sd ' ' - | sed 's/^/  /'
pages

title "A bad release, all servers at once"
play release.yml -e page_status=500 -e '{"page_text": "version 2"}' | recap
pages
play release.yml >/dev/null
title "The same bad release, one server at a time"
play release.yml -e page_status=500 -e '{"page_text": "version 2"}' -e batch=1 | recap
pages
echo "  back to the old version:"
play release.yml -e batch=1 | recap
pages

title "web2 is lost; an empty machine takes its place"
docker rm -fv $P-web2 >/dev/null
n=web2 start; letin web2; sleep 1
echo "  before: $(on web2 'curl -s -m 2 http://127.0.0.1/ || echo no answer')"
play site.yml | recap
pages

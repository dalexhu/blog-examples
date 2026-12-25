#!/bin/sh
# What Ansible does for a few servers, and the ways it can fool you. Needs only Docker.
set -eu
cd "$(dirname "$0")"
P=zlab-ans; NODES="web1 web2 web3"
cleanup() { docker rm -fv $P-ctl $P-web1 $P-web2 $P-web3 >/dev/null 2>&1 || true; docker network rm $P-net >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup
docker build -q -t $P-node . >/dev/null
docker network create $P-net >/dev/null
for n in $NODES ctl; do docker run -d --name $P-$n --hostname $n --network $P-net --network-alias $n $P-node >/dev/null; done
docker cp -q play $P-ctl:/play
ctl() { docker exec -w /play $P-ctl "$@"; }
on() { n=$1; shift; docker exec $P-$n sh -c "$*"; }
ctl ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519
key=$(ctl cat /root/.ssh/id_ed25519.pub)
for n in $NODES; do on $n "umask 077; echo '$key' > /root/.ssh/authorized_keys"; done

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
play release.yml >/dev/null

title "Two at a time, and only web1 fails: the rest goes on"
ctl sh -c 'mkdir -p host_vars; echo "page_status: 500" > host_vars/web1.yml'
play release.yml -e '{"page_text": "version 2"}' -e batch=2 | recap
pages
play release.yml -e page_status=200 >/dev/null
title "The same, with max_fail_percentage: 0"
play release.yml -e '{"page_text": "version 2"}' -e batch=2 -e max_fail=0 | recap
pages
ctl rm host_vars/web1.yml
play release.yml >/dev/null

title "Trap: --check skips commands"
echo "  --check: $(play check-skips.yml --check | recap)"
echo "  1st run: $(play check-skips.yml | recap)"
echo "  2nd run: $(play check-skips.yml | recap)"

title "Trap: the handler that never ran"
V='{"page_text": "version 3"}'
echo "  a later step fails: $(play handler-lost.yml -e "$V" -e later_step=false | recap)"
echo "  fixed, run again:   $(play handler-lost.yml -e "$V" -e later_step=true | recap)"
echo "  in the file: $(on web1 'grep -o "version [0-9]" /etc/nginx/nginx.conf'); served: $(on web1 'curl -s http://127.0.0.1/')"
play release.yml >/dev/null; on web1 'nginx -s reload 2>/dev/null'
echo "  with --force-handlers: $(play handler-lost.yml --force-handlers -e "$V" -e later_step=false | recap)"
echo "  in the file: $(on web1 'grep -o "version [0-9]" /etc/nginx/nginx.conf'); served: $(on web1 'sleep 1; curl -s http://127.0.0.1/')"

title "Trap: deleted from the playbook, still on the server"
play files.yml -e '{"jobs": ["report", "old-sync"]}' >/dev/null
play files.yml -e '{"jobs": ["report"]}' | recap
echo "  still there: $(on web1 'ls /etc/demo-jobs | grep old-sync')"
play files.yml -e '{"jobs": ["report"], "gone": ["old-sync"]}' | recap
echo "  after state: absent: $(on web1 'ls /etc/demo-jobs')"

title "Trap: --diff can print a password that Vault keeps encrypted"
ctl sh -c 'echo demo-vault-pass > /root/vp; echo "db_password: not-a-real-one" > vault.yml; ansible-vault encrypt --vault-password-file /root/vp vault.yml 2>/dev/null'
echo "  in Git:                           $(ctl head -c 14 vault.yml)"
secret() { ctl "$@" secret.yml --check --diff --vault-password-file /root/vp 2>/dev/null | grep -E 'DB_PASSWORD' || echo "(not shown)"; }
echo "  ansible-core 2.18.6:              $(secret /opt/ansible-old/bin/ansible-playbook)"
echo "  ansible-core 2.22.1:              $(secret ansible-playbook)"
echo "  ansible-core 2.18.6, diff: false: $(secret /opt/ansible-old/bin/ansible-playbook -e show_diff=false)"

#!/bin/sh
# Ansible runs that look fine and did not do the job. Needs only Docker.
set -eu
cd "$(dirname "$0")"
P=zlab-ansg; NODES="web1 web2 web3"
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

play release.yml >/dev/null
on web1 "service nginx status >/dev/null" || for n in $NODES; do on $n "service nginx start >/dev/null"; done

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

title "--check skips commands"
echo "  --check: $(play check-skips.yml --check | recap)"
echo "  1st run: $(play check-skips.yml | recap)"
echo "  2nd run: $(play check-skips.yml | recap)"

echo "  a later step needs the output:"
play check-register.yml --check | grep -oE "undefined|has no attribute 'stdout'|fatal: .web1." | sort -u | paste -sd ' ' - | sed 's/^/    without check_mode: false: /'
echo "    with check_mode: false:    $(play check-register.yml --check -e always_read=true | recap)"

title "The handler that never ran"
V='{"page_text": "version 3"}'
echo "  a later step fails: $(play handler-lost.yml -e "$V" -e later_step=false | recap)"
echo "  fixed, run again:   $(play handler-lost.yml -e "$V" -e later_step=true | recap)"
echo "  in the file: $(on web1 'grep -o "version [0-9]" /etc/nginx/nginx.conf'); served: $(on web1 'curl -s http://127.0.0.1/')"
play release.yml >/dev/null; on web1 'nginx -s reload 2>/dev/null'
echo "  with --force-handlers: $(play handler-lost.yml --force-handlers -e "$V" -e later_step=false | recap)"
echo "  in the file: $(on web1 'grep -o "version [0-9]" /etc/nginx/nginx.conf'); served: $(on web1 'sleep 1; curl -s http://127.0.0.1/')"

title "Deleted from the playbook, still on the server"
play files.yml -e '{"jobs": ["report", "old-sync"]}' >/dev/null
play files.yml -e '{"jobs": ["report"]}' | recap
echo "  still there: $(on web1 'ls /etc/demo-jobs | grep old-sync')"
play files.yml -e '{"jobs": ["report"], "gone": ["old-sync"]}' | recap
echo "  after state: absent: $(on web1 'ls /etc/demo-jobs')"

code() { rc=0; ctl ansible-playbook "$@" >/dev/null 2>&1 || rc=$?; echo $rc; }
title "A group name with a typo"
play wrong-group.yml | grep -iE 'no hosts matched|could not match' | sed 's/^/  /'
echo "  exit code: $(code wrong-group.yml)"

title "A variable name with a typo, and a default"
ctl sh -c 'mkdir -p host_vars; echo "keep_alive: 20" > host_vars/web1.yml'
play typo.yml | recap
echo "  wanted 20, got: $(on web1 'cat /etc/demo-keepalive')"
ctl rm host_vars/web1.yml

title "A backup that failed inside a pipe"
echo "  plain:    $(play pipe.yml | recap), size of the backup: $(on web1 'zcat /tmp/backup.gz | wc -c') bytes"
echo "  pipefail: $(play pipe.yml -e safe=true | recap)"

title "One server is switched off during the run"
docker stop -t 0 $P-web3 >/dev/null
play release.yml -e '{"page_text": "version 4"}' | recap
echo "  exit code: $(code release.yml -e '{"page_text": "version 4"}')"
docker start $P-web3 >/dev/null; on web3 'service nginx start >/dev/null'; sleep 1
pages

title "--diff can print a password that Vault keeps encrypted"
ctl sh -c 'echo demo-vault-pass > /root/vp; echo "db_password: not-a-real-one" > vault.yml; ansible-vault encrypt --vault-password-file /root/vp vault.yml 2>/dev/null'
echo "  in Git:                           $(ctl head -c 14 vault.yml)"
# "Not shown" only counts if the step really ran and would have written the file.
secret() {
  want=$1; shift
  out=$(ctl "$@" secret.yml --check --diff --vault-password-file /root/vp 2>&1) || { echo "the playbook failed, this says nothing about the password"; exit 1; }
  echo "$out" | grep -qE '^web1 +: ok=1 +changed=1 ' || { echo "the step did not run, this says nothing about the password"; exit 1; }
  line=$(echo "$out" | grep DB_PASSWORD || echo "(not shown)")
  [ "$line" = "$want" ] || { echo "expected $want"; exit 1; }
  echo "$line"
}
s1=$(secret '+DB_PASSWORD=not-a-real-one' /opt/ansible-old/bin/ansible-playbook) || { echo "  $s1" >&2; exit 1; }
s2=$(secret '+DB_PASSWORD=$REDACTED$' ansible-playbook) || { echo "  $s2" >&2; exit 1; }
s3=$(secret '(not shown)' /opt/ansible-old/bin/ansible-playbook -e show_diff=false) || { echo "  $s3" >&2; exit 1; }
echo "  ansible-core 2.18.6:              $s1"
echo "  ansible-core 2.22.1:              $s2"
echo "  ansible-core 2.18.6, diff: false: $s3"

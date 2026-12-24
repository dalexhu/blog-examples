#!/bin/sh
# Three guardrails for an assistant that runs commands, and what each of them does not stop.
set -eu
cd "$(dirname "$0")"
N="zlab-guardrails-$$"
trap 'docker rm -f "$N" >/dev/null 2>&1 || true; docker rmi "$N" >/dev/null 2>&1 || true' EXIT
docker build -q -t "$N" . >/dev/null
docker run -d --name "$N" "$N" >/dev/null
in_box() { docker exec -i "$N" sh -c "$1"; }
until in_box 'nc -z 127.0.0.1 22' 2>/dev/null; do sleep 0.2; done

ask_guard() {
  verdict=$(jq_input "$1" | docker exec -i "$N" guard.sh | docker exec -i "$N" jq -r '.hookSpecificOutput.permissionDecision')
  printf '   %-6s %s\n' "${verdict:-pass}" "$1"
}
jq_input() { docker exec "$N" jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}'; }

echo "== 1. the hook looks at the command before it runs"
ask_guard "ssh prod-app status"
ask_guard "ssh prod-app systemctl restart app"
ask_guard "ssh test-app systemctl restart app"

echo "== 2. the same restart, written differently"
ask_guard 'H=prod; ssh $H-app systemctl restart app'
ask_guard "ssh prod-app sh /tmp/fix.sh"

echo "== 3. a key that can only read refuses it on the server"
in_box 'ssh -i /root/assistant prod-app status' | sed 's/^/   /'
in_box 'H=prod; ssh -i /root/assistant $H-app systemctl restart app; echo "exit $?"' 2>&1 | sed 's/^/   /'
in_box 'ssh -i /root/assistant prod-app "status; rm /srv/app/state"; echo "exit $?"' 2>&1 | sed 's/^/   /'

echo "== 4. stopping the command here does not stop it there"
docker exec -d "$N" sh -c 'exec ssh -i /root/admin prod-app "for i in 1 2 3 4 5 6; do echo changed \$i >> /srv/app/changes; sleep 1; done"'
sleep 2.5
in_box 'pkill -x ssh'
before=$(in_box 'wc -l < /srv/app/changes'); sleep 5; after=$(in_box 'wc -l < /srv/app/changes')
echo "   ssh killed after $before of 6 changes; five seconds later: $after"

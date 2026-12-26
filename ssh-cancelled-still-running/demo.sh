# Client and server are the same container. The user "deploy" stands for the account on the server.
set -eu
ssh-keygen -A >/dev/null; adduser -D -s /bin/bash deploy; passwd -u deploy >/dev/null 2>&1
mkdir -p /home/deploy/.ssh /root/.ssh; ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519
cp /root/.ssh/id_ed25519.pub /home/deploy/.ssh/authorized_keys; chown -R deploy /home/deploy/.ssh; chmod 700 /home/deploy/.ssh
printf 'Host *\n  StrictHostKeyChecking no\n  LogLevel ERROR\n  User deploy\n' > /root/.ssh/config
/usr/sbin/sshd -o MaxStartups=50
ssh localhost true
row() { printf '%-46s%s\n' "$1" "$2"; }
clean() { pkill -9 -u deploy || true; sleep 0.3; }
mkdir -m 777 /tmp/done /tmp/rows

# The work takes 3 seconds and then writes the file DONE. The client is stopped after 1 second.
cancel() { # number, label, signal, ssh options, command
  local cmd="touch /tmp/done/$1.started; ${5//DONE//tmp/done/$1}" pid
  ssh $4 localhost "$cmd" </dev/null >/dev/null 2>&1 & pid=$!
  sleep 1; kill -"$3" $pid 2>/dev/null || true; wait $pid 2>/dev/null || true
  sleep 4
  [ -e /tmp/done/$1.started ] || { echo "$2: the work never started" >&2; exit 1; }
  [ -e /tmp/done/$1 ] && row "$2" 'finished anyway' > /tmp/rows/$1 || row "$2" 'stopped' > /tmp/rows/$1
}
work='sleep 3; touch DONE'
echo '== the ssh command is stopped after 1 of 3 seconds. The work on the server:'
pids=
cancel 1 'interrupted (SIGINT, like Ctrl+C)' INT  ''    "$work" & pids="$pids $!"
cancel 2 'killed by a timeout (SIGTERM)'     TERM ''    "$work" & pids="$pids $!"
cancel 3 'kill -9'                           KILL ''    "$work" & pids="$pids $!"
cancel 4 'it prints something each second'   TERM ''    'for i in 1 2 3; do sleep 1; echo $i; done; touch DONE' & pids="$pids $!"
cancel 5 'the same, printed to a file'       TERM ''    'for i in 1 2 3; do sleep 1; echo $i; done > /tmp/log; touch DONE' & pids="$pids $!"
cancel 6 'ssh -tt'                           TERM '-tt' "$work" & pids="$pids $!"
cancel 7 'ssh -tt, with nohup'               TERM '-tt' "nohup sh -c '$work' >/dev/null 2>&1" & pids="$pids $!"
cancel 8 'timeout 2 on the server'           TERM ''    "timeout 2 sh -c '$work'" & pids="$pids $!"
for p in $pids; do wait "$p"; done; cat /tmp/rows/*

echo '== cancelled after 0.7 s and started again, three times'
clean; for i in 1 2 3; do timeout 0.7 ssh localhost 'sleep 20' </dev/null || true; done
row 'copies of the job on the server' "$(pgrep -u deploy -xc sleep || true)"
clean; for i in 1 2 3; do timeout 0.7 ssh localhost "flock -n /tmp/lock sleep 20 || echo 'already running'" </dev/null || true; done
row 'copies of the job, with flock' "$(pgrep -u deploy -xc sleep || true)"

echo '== looking for the job and ending it'
clean; timeout 1 ssh localhost 'bash -c "sleep 30; touch /tmp/later"' </dev/null || true
list() { ps -o ppid=,args= -u deploy | sed -E 's/^ *//; s/^([2-9]|[0-9]{2,}) /bash /' | grep -E 'sleep|later' || echo '(nothing)'; }
echo 'parent and command:'; list
pid=$(pgrep -u deploy -f 'bash -c.*later' | head -1); group=$(ps -o pgid= -p "$pid" | tr -d ' ')
kill "$pid"; sleep 0.3; echo 'after kill <pid>:'; list
kill -- "-$group"; sleep 0.3; echo 'after kill -- -<group>:'; list

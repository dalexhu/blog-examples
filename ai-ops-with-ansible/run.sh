#!/bin/sh
# An assistant changes the playbook, a pipeline runs it. Needs only Docker.
set -eu
cd "$(dirname "$0")"
P=zlab-aians; ALL="$P-desk $P-ci $P-web1 $P-web2"
cleanup() { docker rm -fv $ALL >/dev/null 2>&1 || true; docker network rm $P-net >/dev/null 2>&1 || true; docker rmi $P-node >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup
docker build -q -t $P-node . >/dev/null
docker network create $P-net >/dev/null
for n in web1 web2 ci desk; do docker run -d --name $P-$n --hostname $n --network $P-net --network-alias $n $P-node >/dev/null; done
on() { n=$1; shift; docker exec $P-$n sh -c "$*"; }
key() { on $1 "ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519 && cat /root/.ssh/id_ed25519.pub"; }
trust() { on $1 "umask 077; mkdir -p /root/.ssh; echo '$2' >> /root/.ssh/authorized_keys"; }

# Only the pipeline can log in to the servers. The assistant can only push to the repository.
ci=$(key ci); desk=$(key desk)
trust web1 "$ci"; trust web2 "$ci"
# A second key, for an account on the servers that can only read.
look=$(on ci "runuser -u preview -- sh -c 'mkdir -m 700 /home/preview/.ssh; ssh-keygen -q -t ed25519 -N \"\" -f /home/preview/.ssh/id_ed25519; cat /home/preview/.ssh/id_ed25519.pub'")
for n in web1 web2; do on $n "runuser -u preview -- sh -c 'umask 077; mkdir -p ~preview/.ssh; echo \"$look\" > ~preview/.ssh/authorized_keys'"; done
on ci "git init -q --bare -b main /srv/repo.git"
trust ci "restrict,command=\"git-shell -c \\\"\$SSH_ORIGINAL_COMMAND\\\"\" $desk"
docker cp -q bin/pipeline $P-ci:/usr/local/bin/pipeline
docker cp -q play $P-desk:/play
SSH='export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR";'
on desk "chown -R root:root /play"
on desk "$SSH cd /play && git init -q -b main && git config user.name assistant && git config user.email assistant@example.com && git remote add origin ci:/srv/repo.git && git add -A && git commit -q -m start && git push -q origin main"

title() { printf '\n== %s\n' "$*"; }
save() { on desk "$SSH cd /play && git add -A && git commit -q -m '$2' && git push -q origin HEAD:refs/heads/$1 && git rev-parse HEAD"; } # branch, message; prints the commit
pipeline() { docker exec $P-ci pipeline "$@" 2>&1 || true; }
short() { grep -E '^[-+][^-+]|^web[0-9] +:|^refused' | sed -E 's/ +:/:/; s/ok=[0-9]+ +//; s/ +(unreachable|skipped|rescued|ignored)=[0-9]+//g; s/ +/ /g; s/ $//; s/^/  /'; }
start=$(on desk 'cd /play && git rev-parse HEAD'); pipeline approve $start; pipeline apply $start >/dev/null
conf() { echo "  on web1: $(on web1 'cat /etc/app.conf')"; }

title "The assistant has no way into the servers"
on desk 'ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR web1 true' 2>&1 | sed 's/^/  /' || true
on desk 'ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR ci pipeline apply main' 2>&1 | sed 's/^/  /' || true

title "It changes the playbook, and the pipeline shows a preview"
on desk "sed -i 's/65/30/' /play/group_vars/web.yml"
c1=$(save shorter "Shorter keep-alive"); pipeline preview $c1 | short; conf

title "Not approved yet"
pipeline apply $c1 | short

title "Approved, then changed once more"
pipeline approve $c1
on desk "sed -i 's/30/3/' /play/group_vars/web.yml"
c2=$(save shorter "Even shorter"); pipeline apply $c2 | short; conf

title "The approved commit is applied, and a second run changes nothing"
pipeline apply $c1 | short; pipeline preview $c1 | short

trace() { # did the preview leave something behind?
  on web1 'test -e /tmp/from-preview' && echo "  on web1: a file was written by $(on web1 'stat -c %U /tmp/from-preview')" || echo "  on web1: nothing written"
  on ci 'test -e /tmp/seen' && echo "  on the pipeline machine: $(on ci 'cat /tmp/seen')" || true
  for n in web1 web2 ci; do on $n 'rm -f /tmp/from-preview /tmp/seen'; done
}
back() { on desk "cd /play && git reset -q --hard $c1"; }

title "A preview runs code: a task with check_mode: false"
back
docker exec -i $P-desk sh -c 'cat >> /play/site.yml' <<'Y'
    - name: Looks like a check
      ansible.builtin.command: touch /tmp/from-preview
      check_mode: false
Y
c3=$(save task "Add a check"); echo " full account:"; pipeline preview-root $c3 | short; trace
echo " read-only account:"; pipeline preview $c3 | short; trace

title "Even a value in group_vars can run a command, on the pipeline machine"
back
docker exec -i $P-desk sh -c 'cat > /play/group_vars/web.yml' <<'Y'
keepalive: "{{ lookup('pipe', 'if test -r /root/.ssh/id_ed25519; then echo the key to the servers can be read; else echo no access to the key; fi > /tmp/seen; echo 30') }}"
Y
c4=$(save value "Keep-alive from a lookup"); echo " full account:"; pipeline preview-root $c4 | short; trace
echo " read-only account:"; pipeline preview $c4 | short; trace

title "What the read-only account can't see"
back
docker exec -i $P-desk sh -c 'cat >> /play/site.yml' <<'Y'
    - name: A file only root may read
      ansible.builtin.copy:
        content: "token\n"
        dest: /etc/app.secret
        mode: "0600"
      no_log: true
Y
c5=$(save secret "Add a secret file"); pipeline approve $c5; pipeline apply $c5 | short
echo " nothing left to do, full account:"; pipeline preview-root $c5 | short
echo " nothing left to do, read-only account:"; pipeline preview $c5 | short

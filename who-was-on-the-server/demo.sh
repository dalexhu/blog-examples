#!/bin/sh
# Runs inside the container: one SSH server, two people, and what the log knows about them.
set -eu
apk add --quiet --no-progress openssh-server openssh-client-default
adduser -D ops && echo "ops:$(head -c 18 /dev/urandom | base64)" | chpasswd 2>/dev/null
ssh-keygen -A >/dev/null
for k in shared ann ben bastion; do ssh-keygen -q -t ed25519 -N '' -C "$k" -f /root/$k; done
mkdir -p /home/ops/.ssh; keys=/home/ops/.ssh/authorized_keys; : > $keys; chown -R ops /home/ops/.ssh; chmod 700 /home/ops/.ssh
/usr/sbin/sshd -E /tmp/log -o PasswordAuthentication=no

# as KEY FROM COMMAND: log in as "ops"; 127.0.0.x stands for different computers
as() { ssh -q -i /root/$1 -b $2 -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=no ops@127.0.0.1 "$3"; }
log() { sed -n "$((seen + 1)),\$p" /tmp/log | grep Accepted | sed -E 's/ port [0-9]+ ssh2//; s/^/   /; s/(SHA256:.{8}).*/\1.../'; }
mark() { seen=$(wc -l < /tmp/log); }

echo "== one key for everybody, from the same office address"
cat /root/shared.pub > $keys; mark
as shared 127.0.0.1 'echo ok > /tmp/a'; as shared 127.0.0.1 'rm /tmp/a'
log; echo "   which of the two lines was Ben? The log cannot say."

echo "== a key for each person, same account"
cat /root/ann.pub /root/ben.pub > $keys; mark
as ann 127.0.0.1 'echo ok > /tmp/a'; as ben 127.0.0.1 'rm /tmp/a'
log
for p in ann ben; do echo "   $p is $(ssh-keygen -lf /root/$p.pub | cut -d' ' -f2 | cut -c1-15)..."; done
echo "   lines in the log that mention the deleted file: $(grep -c '/tmp/a' /tmp/log || true)"

echo "== only the bastion's key is left, and only from its address"
printf 'from="127.0.0.2" %s\n' "$(cat /root/bastion.pub)" > $keys
try() { if as "$1" "$2" true 2>/dev/null; then echo "   $3: let in"; else echo "   $3: refused"; fi; }
try bastion 127.0.0.2 "through the bastion            "
try ann     127.0.0.1 "Ann's old key, straight in     "
try bastion 127.0.0.1 "a stolen bastion key, elsewhere"

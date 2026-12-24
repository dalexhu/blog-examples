FROM alpine:3.22
RUN apk add --no-cache openssh jq && ssh-keygen -A && passwd -d root && mkdir -p /srv/app /root/.ssh \
 && echo running > /srv/app/state && echo "10:00 started" > /srv/app/app.log
COPY guard.sh readonly-shell.sh /usr/local/bin/
RUN chmod 755 /usr/local/bin/*.sh && chmod 700 /root/.ssh \
 && ssh-keygen -q -t ed25519 -N '' -f /root/admin && ssh-keygen -q -t ed25519 -N '' -f /root/assistant \
 && { cat /root/admin.pub; echo "restrict,command=\"/usr/local/bin/readonly-shell.sh\" $(cat /root/assistant.pub)"; } > /root/.ssh/authorized_keys \
 && printf 'Host prod-app\n  HostName 127.0.0.1\n  StrictHostKeyChecking no\n  LogLevel ERROR\n  IdentitiesOnly yes\n' > /root/.ssh/config \
 && chmod 600 /root/.ssh/*
CMD ["/usr/sbin/sshd", "-D", "-e"]

# One image for the control node, the load balancer and the three servers.
FROM debian:13-slim
RUN apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends openssh-server openssh-client python3 python3-apt python3-venv nginx curl procps >/dev/null \
 && python3 -m venv /opt/ansible && /opt/ansible/bin/pip install -q ansible-core==2.22.1 \
 && ln -s /opt/ansible/bin/ansible* /usr/local/bin/ \
 && mkdir -p /run/sshd && install -d -m 700 /root/.ssh \
 && ssh-keygen -q -t ed25519 -N '' -f /root/.ssh/id_ed25519 && cp /root/.ssh/id_ed25519.pub /root/.ssh/authorized_keys
COPY node/ /node/
RUN sh /node/packages.sh
CMD ["sh", "/node/boot.sh"]

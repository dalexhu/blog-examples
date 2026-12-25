# One image for the control node and the three servers.
FROM debian:13-slim
RUN apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends openssh-server openssh-client python3 python3-apt python3-venv nginx curl >/dev/null \
 && rm -rf /var/lib/apt/lists/* \
 && python3 -m venv /opt/ansible && /opt/ansible/bin/pip install -q ansible-core==2.22.1 \
 && python3 -m venv /opt/ansible-old && /opt/ansible-old/bin/pip install -q ansible-core==2.18.6 \
 && ln -s /opt/ansible/bin/ansible* /usr/local/bin/ \
 && mkdir -p /run/sshd /root/.ssh && chmod 700 /root/.ssh
CMD ["/usr/sbin/sshd", "-D"]

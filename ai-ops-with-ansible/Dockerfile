# One image for the assistant's desk, the pipeline machine and the servers.
FROM debian:13-slim
RUN apt-get update -qq \
 && apt-get install -y -qq --no-install-recommends openssh-server openssh-client python3 python3-venv git >/dev/null \
 && rm -rf /var/lib/apt/lists/* \
 && python3 -m venv /opt/ansible && /opt/ansible/bin/pip install -q ansible-core==2.22.1 \
 && ln -s /opt/ansible/bin/ansible* /usr/local/bin/ \
 && useradd -m -s /bin/bash preview \
 && mkdir -p /run/sshd /root/.ssh && chmod 700 /root/.ssh
CMD ["/usr/sbin/sshd", "-D"]

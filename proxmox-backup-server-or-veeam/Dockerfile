FROM debian:trixie-slim
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends ca-certificates curl >/dev/null \
 && curl -fsSL https://enterprise.proxmox.com/debian/proxmox-archive-keyring-trixie.gpg -o /usr/share/keyrings/proxmox-archive-keyring.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/proxmox-archive-keyring.gpg] http://download.proxmox.com/debian/pbs trixie pbs-no-subscription" > /etc/apt/sources.list.d/pbs.list \
 && apt-get update -qq
RUN DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends proxmox-backup-server proxmox-backup-client >/dev/null 2>/tmp/err || (tail -30 /tmp/err; exit 1)

#!/bin/bash
# Runs inside the container. All data and passwords here are made up.
set -euo pipefail
BIN=/usr/lib/x86_64-linux-gnu/proxmox-backup
step() { printf '\n== %s\n' "$*"; }
used() { du -sm /store/.chunks | cut -f1; }

step "start Proxmox Backup Server"
install -d -m 700 -o backup -g backup /etc/proxmox-backup
printf 'user: root@pam\n\tcomment Superuser\n' > /etc/proxmox-backup/user.cfg
chown root:backup /etc/proxmox-backup/user.cfg; chmod 640 /etc/proxmox-backup/user.cfg
install -d -o backup -g backup /run/proxmox-backup /var/log/proxmox-backup /var/log/proxmox-backup/api
"$BIN/proxmox-backup-api" >/tmp/api.log 2>&1 &
for _ in $(seq 60); do [ -e /run/proxmox-backup/api.pid ] && break; sleep 1; done; sleep 2
su -s /bin/bash backup -c "$BIN/proxmox-backup-proxy" >/tmp/proxy.log 2>&1 &
for _ in $(seq 60); do curl -ks https://localhost:8007/ >/dev/null && break; sleep 1; done

proxmox-backup-manager datastore create demo /store >/dev/null
proxmox-backup-manager user create demo@pbs --password fake-password-1 >/dev/null
proxmox-backup-manager acl update /datastore/demo DatastoreAdmin --auth-id demo@pbs >/dev/null
export PBS_REPOSITORY='demo@pbs@localhost:demo' PBS_PASSWORD=fake-password-1
PBS_FINGERPRINT=$(proxmox-backup-manager cert info | sed -n 's/^Fingerprint (sha256): //p'); export PBS_FINGERPRINT
proxmox-backup-client version

backup() { proxmox-backup-client backup disk.img:/tmp/disk.img --backup-id vm1 --keyfile /tmp/key.json 2>&1 \
  | grep -E 'had to backup|backup was done|Duration' || true; }

step "a 400 MiB disk: 300 MiB of random data, 100 MiB empty; encrypted on the client"
proxmox-backup-client key create /tmp/key.json --kdf none 2>/dev/null
head -c 300M /dev/urandom > /tmp/disk.img; truncate -s 400M /tmp/disk.img
backup; echo "store: $(used) MiB"

step "change 1 MiB, back up again"
sleep 2
head -c 1M /dev/urandom | dd of=/tmp/disk.img bs=1M seek=100 conv=notrunc status=none
sum=$(sha256sum < /tmp/disk.img)
backup; echo "store: $(used) MiB"

mapfile -t snaps < <(proxmox-backup-client snapshot list --output-format json \
  | grep -oE '"backup-time":[0-9]+' | cut -d: -f2 | sort -n | while read -r t; do date -u -d "@$t" +host/vm1/%FT%TZ; done)

step "restore the second backup with the key, then with a different key"
proxmox-backup-client restore "${snaps[1]}" disk.img /tmp/out.img --keyfile /tmp/key.json
[ "$sum" = "$(sha256sum < /tmp/out.img)" ] && echo "with the key: identical"
proxmox-backup-client key create /tmp/other.json --kdf none 2>/dev/null
if proxmox-backup-client restore "${snaps[1]}" disk.img /tmp/no.img --keyfile /tmp/other.json 2>/tmp/err; then echo "unexpected success"; else echo "with another key: $(head -1 /tmp/err)"; fi

step "damage one stored chunk, then verify"
proxmox-backup-manager verify demo >/tmp/v0 2>&1 && echo "verify before: ok"
chunk=$(find /store/.chunks -type f -size +3M | sort | head -1)
printf 'X' | dd of="$chunk" bs=1 seek=2000000 conv=notrunc status=none
echo "snapshots still listed: ${#snaps[@]}"
if proxmox-backup-manager verify demo --ignore-verified false >/tmp/v1 2>&1; then echo "verify after: ok"; else echo "verify after: FAILED"; fi
grep -iE 'corrupt|failed|bad|error' /tmp/v1 | head -6

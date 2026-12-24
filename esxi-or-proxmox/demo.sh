#!/bin/sh
# Runs inside the container. Shows what qemu-img does with VMware disks.
set -eu
apk add -q --no-progress qemu-img >/dev/null
cd /tmp
io() { qemu-io -f vmdk -c "$1" "$2" >/dev/null; }

echo "== a 1 GiB VMware disk with 1 MiB of data, then a snapshot, then a change"
qemu-img create -q -f vmdk base.vmdk 1G
io 'write -P 0x11 0 1M' base.vmdk
qemu-img create -q -f vmdk -b base.vmdk -F vmdk snap.vmdk
io 'write -P 0x22 0 1M' snap.vmdk

echo "== convert the base disk only, and the snapshot disk"
qemu-img convert -f vmdk -O qcow2 base.vmdk from-base.qcow2 && echo "base disk: exit code 0"
qemu-img convert -f vmdk -O qcow2 snap.vmdk from-snap.qcow2 && echo "snapshot disk: exit code 0"

check() {
  if qemu-io -f qcow2 -c 'read -P 0x22 0 1M' "$1" | grep -q 'verification failed'; then echo "$1: OLD data"; else echo "$1: current data"; fi
}
check from-base.qcow2
check from-snap.qcow2

echo "== compare with the source"
qemu-img compare -f vmdk -F qcow2 snap.vmdk from-snap.qcow2
qemu-img compare -f vmdk -F qcow2 snap.vmdk from-base.qcow2 || true

echo "== an ESXi-style flat disk has two files; the descriptor alone is not enough"
qemu-img create -q -f vmdk -o subformat=monolithicFlat flat.vmdk 64M
ls -1s flat*.vmdk
mkdir moved && cp flat.vmdk moved/
qemu-img info moved/flat.vmdk 2>&1 | tail -1 || true

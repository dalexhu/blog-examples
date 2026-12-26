#!/usr/bin/env bash
# What sharing one base image between qcow2 disks saves, and what goes wrong when the base changes.
# Everything happens in a container; no virtual machine is started.
set -euo pipefail
docker run --rm -i alpine:3.22 sh -eu <<'IN'
apk add -q qemu-img >/dev/null
cd /tmp
# Write or read a pattern the way a virtual machine would write or read its disk.
write() { qemu-io -f qcow2 -c "write -P $2 $3 $4" "$1" >/dev/null; }
# Every answer below should be yes. Anything else is remembered, and the script ends with an error.
holds() {
  if out=$(qemu-io -r -f qcow2 -c "read -P $2 $3 64k" "$1" 2>&1); then rc=0; else rc=$?; fi
  case "$rc $out" in *'verification failed'*) echo no; touch bad;; 0*) echo yes;; *) echo "can't read it"; touch bad;; esac
}
size() { du -k "$1" | awk '{printf "%.1f MiB\n", $1 / 1024}'; }

# A stand-in for a system image: 3 GiB, 100 MiB of random data and 300 MiB that compresses well.
qemu-img create -q -f raw r.img 3G
dd if=/dev/urandom of=r.img bs=1M count=100 conv=notrunc 2>/dev/null
yes system | dd of=r.img bs=1M count=300 seek=200 conv=notrunc iflag=fullblock 2>/dev/null
qemu-img convert -c -O qcow2 -f raw r.img base-v1.qcow2 && rm r.img
write base-v1.qcow2 0xaa 1G 1M
cp base-v1.qcow2 base.qcow2

echo "== two nodes, 32 GiB each, on one base"
for n in node01 node02; do qemu-img create -q -f qcow2 -F qcow2 -b base.qcow2 $n.qcow2 32G; done
echo "   base $(size base.qcow2), node01 $(size node01.qcow2), node02 $(size node02.qcow2)"
write node01.qcow2 0x11 1G 64k
echo "   node01 reads its own change: $(holds node01.qcow2 0x11 1G); node02 still reads the base: $(holds node02.qcow2 0xaa 1G)"

echo "== snapshot and roll back"
qemu-img snapshot -c clean node01.qcow2
write node01.qcow2 0x33 1G 64k
qemu-img snapshot -a clean node01.qcow2
echo "   back to the state of the snapshot: $(holds node01.qcow2 0x11 1G)"

echo "== a copy that needs no base"
qemu-img convert -O qcow2 node01.qcow2 standalone.qcow2
qemu-img convert -c -O qcow2 node01.qcow2 compressed.qcow2
echo "   standalone $(size standalone.qcow2), compressed $(size compressed.qcow2)"
echo "   $(qemu-img compare node01.qcow2 standalone.qcow2) Snapshots in the copy: $(qemu-img snapshot -l standalone.qcow2 | grep -c clean || true)"

echo "== somebody replaces the base with a newer image"
write base.qcow2 0xbb 1G 1M
echo "   node02 now reads the new base: $(holds node02.qcow2 0xbb 1G)"
echo "   node01 reads its own block: $(holds node01.qcow2 0x11 1G), and new data right next to it: $(holds node01.qcow2 0xbb 1048640k)"
echo "   qemu-img check: $(qemu-img check node01.qcow2 | head -1)"
echo "   the standalone copy is not affected: $(holds standalone.qcow2 0xaa 1048640k)"

echo "== point the nodes back at the right base"
for n in node01 node02; do qemu-img rebase -u -F qcow2 -b base-v1.qcow2 $n.qcow2; done
echo "   node02 reads the old base again: $(holds node02.qcow2 0xaa 1G)"

echo "== two writers on one disk"
qemu-io -f qcow2 -c 'sleep 4000' node01.qcow2 >/dev/null & first=$!; sleep 1
second=$(qemu-io -f qcow2 -c 'write 0 4k' node01.qcow2 2>&1 | head -1); echo "   $second"
wait $first || { echo "the first writer failed"; exit 1; }
case $second in *'Failed to get "write" lock'*) ;; *) echo "the second writer was not refused"; exit 1;; esac
[ ! -e bad ] || { echo "at least one answer above is not yes"; exit 1; }
IN

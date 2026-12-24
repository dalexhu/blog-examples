#!/bin/sh
# Runs k3s inside a container the way systemd runs it on a real machine:
# if the k3s process ends, start it again; the pods keep running meanwhile.
set -e
if [ -f /sys/fs/cgroup/cgroup.controllers ]; then
  # cgroup v2: move our processes out of the root group, then hand the controllers down
  mkdir -p /sys/fs/cgroup/init
  for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo "$p" > /sys/fs/cgroup/init/cgroup.procs 2>/dev/null || true; done
  for c in $(cat /sys/fs/cgroup/cgroup.controllers); do echo "+$c" > /sys/fs/cgroup/cgroup.subtree_control 2>/dev/null || true; done
fi
set +e
trap 'exit 0' TERM INT
while :; do
  k3s "$@" >> /var/log/k3s.log 2>&1 &
  wait $!
  sleep 2
done

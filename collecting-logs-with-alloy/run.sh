#!/bin/sh
# Start Loki and Alloy, write a few made-up logs, show what arrived, clean up.
set -eu
cd "$(dirname "$0")"
trap 'docker compose down -v --remove-orphans >/dev/null 2>&1' EXIT

docker compose up -d --quiet-pull

echo "waiting for Loki ..."
i=0
until docker compose exec -T device wget -qO- http://loki:3100/ready 2>/dev/null | grep -q ready; do
  i=$((i + 1)); [ "$i" -lt 60 ] || { echo "Loki did not start"; exit 1; }
  sleep 1
done

docker compose exec -T device sh /make-logs.sh
sleep 8

query() {
  echo
  echo "== $1"
  docker run --rm --network zlab-mon-logs_default --entrypoint logcli grafana/logcli:3.7.8 \
    query --addr=http://loki:3100 --since=1h --quiet --forward "$1"
}

query '{job="app"}'
query '{job="app"} | request_id="req-0006"'
query '{job="syslog"}'

echo
echo "== lines dropped by Alloy, by reason"
docker compose exec -T device wget -qO- http://alloy:12345/metrics 2>/dev/null | grep '^loki_process_dropped_lines_total' || true

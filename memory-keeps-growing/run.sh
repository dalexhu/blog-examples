#!/bin/bash
# Four programs whose memory grows. Only one of them has a leak. Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
image=python:3.12-slim
run() { docker run --rm --init --memory "${limit:-600m}" --memory-swap "${limit:-600m}" --shm-size 400m -v "$PWD:/src:ro" $image python /src/demo.py "$@"; }
tmp=$(mktemp -d); trap 'rm -r "$tmp"' EXIT
docker pull -q $image >/dev/null 2>&1 || true
i=0; for what in cache shm kept leak; do i=$((i + 1)); run $what > "$tmp/$i" & done; wait
printf '%-34s%10s%10s%10s%10s\n' 'MB' container anon file shmem
cat "$tmp"/[1-4]
echo '== the same programs with a limit of 150 MB'
i=0; for what in cache shm kept leak; do i=$((i + 1)); { limit=150m; if run $what > "$tmp/x$i" 2>&1; then echo "$what: finished"; else code=$?; [ $code = 137 ] && echo "$what: killed, exit code 137" || cat "$tmp/x$i"; fi; } > "$tmp/r$i" & done; wait
cat "$tmp"/r[1-4]

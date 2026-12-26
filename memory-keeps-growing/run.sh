#!/bin/bash
# Four programs whose memory grows. Only one of them has a leak. Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
image=python:3.12-slim
run() { docker run --rm --init --memory "${limit:-600m}" --memory-swap "${limit:-600m}" --shm-size 400m -v "$PWD:/src:ro" $image python /src/demo.py "$@"; }
tmp=$(mktemp -d); trap 'rm -r "$tmp"; docker rm -fv memory-demo-$$-{1,2,3,4,5} >/dev/null 2>&1 || true' EXIT
docker pull -q $image >/dev/null 2>&1 || true
# A plain wait forgets how the programs ended, so wait for each of them.
all() { for p in $pids; do wait "$p" || { echo 'one of the programs failed'; exit 1; }; done; }
i=0 pids=; for what in cache shm kept leak; do i=$((i + 1)); run $what > "$tmp/$i" & pids="$pids $!"; done; all
printf '%-34s%10s%10s%10s%10s\n' 'MB' container anon file shmem
cat "$tmp"/[1-4]
echo '== the same programs with a limit of 150 MB and no swap'
# --memory-swap is memory plus swap, so the same value means no swap at all.
limited() { docker run -d --name "$1" --memory 150m --memory-swap 150m --shm-size 400m -v "$PWD:/src:ro" $image "${@:2}" >/dev/null; }
result() { docker wait "$1" >/dev/null; docker inspect -f "$2: exit code {{.State.ExitCode}}, OOMKilled {{.State.OOMKilled}}" "$1"; }
i=0 pids=; for what in cache shm kept leak; do i=$((i + 1)); { limited memory-demo-$$-$i python /src/demo.py $what; result memory-demo-$$-$i $what; } > "$tmp/r$i" & pids="$pids $!"; done; all
cat "$tmp"/r[1-4]
# 137 is the limit, 0 is a normal end. Anything else is a mistake in the program.
! grep -vqE 'exit code (0|137),' "$tmp"/r[1-4] || exit 1
echo '== a program that uses no memory, stopped with docker kill'
limited memory-demo-$$-5 sleep 60; docker kill memory-demo-$$-5 >/dev/null; result memory-demo-$$-5 sleep

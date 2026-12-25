#!/bin/bash
# What docker stop does to a server that is answering a request. Needs only Docker and curl.
set -euo pipefail
TIMEFORMAT=%1R LC_ALL=C
cd "$(dirname "$0")"
name=docker-stop-demo-$$
tmp=$(mktemp -d)
trap 'docker ps -aq --filter "name=$name" | xargs docker rm -f >/dev/null 2>&1 || true; rm -r "$tmp"' EXIT
docker image inspect node:24-alpine >/dev/null 2>&1 || docker pull -q node:24-alpine >/dev/null

wait_for() {
  local what=$1 i; shift
  for i in {1..150}; do "$@" >/dev/null 2>&1 && return; sleep 0.2; done
  echo "gave up waiting for $what" >&2; exit 1
}
got_request() { [[ $(docker logs "$1" 2>&1) == *'got a request'* ]]; }

# try <number> <label> <docker options> -- <command>
try() {
  local n=$1 label=$2 c=$name-$1 opts=() port took answer; shift 2
  while [ "$1" != -- ]; do opts+=("$1"); shift; done; shift
  docker run -d --name "$c" -p 127.0.0.1::3000 -v "$PWD:/app:ro" -w /app ${opts[@]+"${opts[@]}"} node:24-alpine "$@" >/dev/null
  port=$(docker port "$c" 3000/tcp | sed 's/.*://')
  # Ask from outside: the port may not be forwarded yet, although the server is up.
  wait_for 'the server' curl -sf -m 2 "http://127.0.0.1:$port/ready"
  curl -s "http://127.0.0.1:$port/" > "$tmp/$n.answer" & local client=$!
  wait_for 'the request' got_request "$c"
  took=$( { time docker stop "$c" >/dev/null; } 2>&1 ) # in tenths of a second
  took=$((10#${took/./}))
  answer=lost; wait "$client" && [ "$(cat "$tmp/$n.answer")" = done ] && answer=answered
  local speed='at once'
  if [ $took -ge 120 ]; then speed='about 14 s'; elif [ $took -ge 90 ]; then speed='about 10 s'; elif [ $took -ge 16 ]; then speed='about 2 s'; fi
  printf '%-44s%-14sexit %-5s%s\n' "$label" "$speed" "$(docker inspect -f '{{.State.ExitCode}}' "$c")" "$answer" > "$tmp/$n"
}

try 01 'no handler'                               -- node plain.mjs &
try 02 'no handler, --init'                --init -- node plain.mjs &
try 03 'handler'                                  -- node graceful.mjs &
try 04 'handler, sh -c "node ..."'                -- sh -c 'node graceful.mjs' &
try 05 'handler, sh -c "node ... | tee log"'      -- sh -c 'node graceful.mjs | tee /tmp/log' &
try 06 'handler, start.sh'                        -- sh start.sh &
try 07 'handler, start.sh with exec'              -- sh start-exec.sh &
try 08 'handler, start.sh, --init'         --init -- sh start.sh &
try 09 'handler, npm start'                       -- npm start &
try 10 'handler, a request of 14 s'               -e WORK_MS=14000 -- node graceful.mjs &
try 11 'the same, --stop-timeout 20'              -e WORK_MS=14000 --stop-timeout 20 -- node graceful.mjs &
wait
[ "$(ls "$tmp" | grep -c '^[0-9]*$')" -eq 11 ]
printf '%-44s%-14s%-10s%s\n' 'started with' 'stopping took' 'code' 'the open request'
cat "$tmp"/[0-9][0-9]

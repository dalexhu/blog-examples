#!/usr/bin/env bash
# Starts the application with a database, then works the schedule through its HTTP interface.
set -euo pipefail
cd "$(dirname "$0")"

NET=zlab-jobs-net DB=zlab-jobs-db APP=zlab-jobs-app-1 IMAGE=zlab-jobs-light
PORT=${PORT:-18090}
URL=http://127.0.0.1:$PORT/jobs
LOG=$(mktemp)

cleanup() {
  docker rm -f "$DB" "$APP" >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
  docker image rm "$IMAGE" >/dev/null 2>&1 || true
  rm -f "$LOG"
}
trap cleanup EXIT

sql()   { docker exec -i "$DB" psql -h 127.0.0.1 -U postgres -qAt -F ' ' -c "$1"; }
title() { printf '\n== %s\n' "$*"; }
fail()  { echo "FAILED: $*" >&2; exit 1; }
expect() {    # expect <what> <wanted> <found>
  [[ "$3" == "$2" ]] || fail "$1: wanted '$2', found '$3'"
  printf '  %-46s %s\n' "$1" "$3"
}
wait_for() {  # wait_for <seconds> <query>: until it returns t
  local i
  for ((i = 0; i < $1 * 4; i++)); do
    [[ "$(sql "$2")" == t ]] && return
    sleep 0.25
  done
  fail "timed out: $2"
}
call()   { curl -sS -u "$1:not-a-secret" -X "$2" "$URL$3" -H 'Content-Type: text/plain' "${@:4}"; }
status() { call "$@" -o /dev/null -w '%{http_code}'; }
start() {     # start [docker options]
  docker rm -f "$APP" >/dev/null 2>&1 || true
  docker run -d --name "$APP" --hostname node-1 --network "$NET" -p "127.0.0.1:$PORT:8080" "$@" "$IMAGE" >/dev/null
  local i
  for ((i = 0; i < 160; i++)); do
    [[ "$(status viewer GET '' 2>/dev/null)" == 200 ]] && return
    sleep 0.25
  done
  docker logs "$APP" | tail -20; fail "the application did not start"
}
runs() { sql "SELECT count(*) FROM job_run WHERE job = '$1'"; }
last() { sql "SELECT status FROM job_run WHERE job = '$1' ORDER BY id DESC LIMIT 1"; }

docker rm -f "$DB" "$APP" >/dev/null 2>&1 || true
docker network rm "$NET" >/dev/null 2>&1 || true
echo "Building the image and running its test (the first time downloads the libraries) ..."
docker build -t "$IMAGE" . >"$LOG" 2>&1 || { tail -30 "$LOG"; exit 1; }
docker network create "$NET" >/dev/null
docker run -d --name "$DB" --network "$NET" -e POSTGRES_PASSWORD=not-a-secret --tmpfs /var/lib/postgresql \
  -v "$PWD/schema.sql:/docker-entrypoint-initdb.d/schema.sql:ro" postgres:18-alpine >/dev/null
for ((i = 0; ; i++)); do
  # Over TCP: the temporary server of the first start only listens on the socket.
  [[ "$(sql "SELECT count(*) = 4 FROM job" 2>/dev/null)" == t ]] && break
  ((i < 120)) || fail "the database did not start"
  sleep 0.5
done
start

title "1. The table becomes the schedule"
sleep 1
docker logs "$APP" 2>&1 | grep -oE 'Job [a-z-]+(:| is NOT).*' | sed 's/^/  /'

title "2. Who may change it, and what is accepted"
expect "viewer changes a cron" 403 "$(status viewer PUT /daily-report/cron -d '* * * * * ?')"
expect "admin, not a cron expression" 400 "$(status admin PUT /daily-report/cron -d 'every day')"
expect "admin, valid but never again" 400 "$(status admin PUT /daily-report/cron -d '0 0 6 1 1 ? 2020')"
echo "  admin, '0 0 6 ? * 2' answers: $(call admin PUT /purge-runs/cron -d '0 0 6 ? * 2')"

title "3. Run once by hand, and the history"
expect "run daily-report" 202 "$(status admin POST /daily-report/run)"
expect "run broken-import" 202 "$(status admin POST /broken-import/run)"
wait_for 10 "SELECT count(*) = 1 FROM job_run WHERE status = 'SUCCESS'"
sql "SELECT job || ': ' || status || ', manual=' || manual || ', ' || node || ', ' || message FROM job_run ORDER BY job" | sed 's/^/  /'

title "4. A new cron without a restart, and no overlap (every second, 4 s of work)"
call admin PUT /daily-report/cron -d '* * * * * ?' >/dev/null
wait_for 25 "SELECT count(*) >= 3 FROM job_run WHERE job = 'daily-report' AND NOT manual"
expect "runs that overlapped" 0 "$(sql "SELECT count(*) FROM job_run a JOIN job_run b ON a.id < b.id AND a.job = b.job AND b.started < coalesce(a.finished, now())")"

title "5. Paused stays paused, also after a new cron and a restart"
call admin POST /daily-report/pause
wait_for 10 "SELECT count(*) = 0 FROM job_run WHERE status = 'RUNNING'"
BEFORE=$(runs daily-report)
call admin PUT /daily-report/cron -d '0/2 * * * * ?' >/dev/null
sleep 4
expect "new runs after a new cron" 0 "$(($(runs daily-report) - BEFORE))"
start; sleep 4
expect "new runs after a restart" 0 "$(($(runs daily-report) - BEFORE))"
call admin POST /daily-report/run; sleep 1
expect "but by hand it still runs" 1 "$(($(runs daily-report) - BEFORE))"
wait_for 10 "SELECT count(*) = 0 FROM job_run WHERE status = 'RUNNING'"

title "6. Stopping the application in the middle of a run"
call admin POST /daily-report/run; sleep 1
docker stop -t 20 "$APP" >/dev/null
expect "wait-for-jobs-to-complete-on-shutdown: true" SUCCESS "$(last daily-report)"
start -e SPRING_QUARTZ_WAITFORJOBSTOCOMPLETEONSHUTDOWN=false
call admin POST /daily-report/run; sleep 1
docker stop -t 20 "$APP" >/dev/null
expect "the default, false" RUNNING "$(last daily-report)"
start
expect "after the next start" INTERRUPTED "$(last daily-report)"

echo; echo "All checks passed."

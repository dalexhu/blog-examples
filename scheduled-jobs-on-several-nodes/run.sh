#!/usr/bin/env bash
# Runs the same job on three nodes in several ways and counts what really happened.
set -euo pipefail
cd "$(dirname "$0")"

NET=zlab-jobs-net DB=zlab-jobs-db IMAGE=zlab-jobs-app
NODES=(1 2 3)
LOG=$(mktemp)

cleanup() {
  docker rm -f "$DB" zlab-jobs-node-{1,2,3} zlab-jobs-tool >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
  docker image rm "$IMAGE" >/dev/null 2>&1 || true
  rm -f "$LOG"
}
trap cleanup EXIT

sql()   { docker exec -i "$DB" psql -h 127.0.0.1 -U postgres -qAt -F ' ' -c "$1"; }
title() { printf '\n== %s\n' "$*"; }
fail()  { echo "FAILED: $*" >&2; exit 1; }

expect() {    # expect <what> <wanted> <found>
  [[ "$3" == "$2" ]] || fail "$1: wanted $2, found $3"
  printf '  %-52s %s\n' "$1" "$3"
}
at_least() {
  (( $3 >= $2 )) || fail "$1: wanted at least $2, found $3"
  printf '  %-52s %s\n' "$1" "$3"
}
wait_for() {  # wait_for <seconds> <query>: until it returns t
  local i
  for ((i = 0; i < $1 * 4; i++)); do
    [[ "$(sql "$2")" == t ]] && return
    sleep 0.25
  done
  fail "timed out: $2"
}

node() {      # node <number> <profile> [docker options]
  local n=$1 profile=$2; shift 2
  docker run -d --name "zlab-jobs-node-$n" --hostname "node-$n" --network "$NET" \
    -e SPRING_PROFILES_ACTIVE="$profile" -e JOB_CRON="$CRON" "$@" "$IMAGE" >/dev/null
}
ready() {     # ready <numbers>: until these nodes have started
  local n i
  for n in "$@"; do
    for ((i = 0; ; i++)); do
      docker logs "zlab-jobs-node-$n" 2>/dev/null | grep READY >/dev/null && break
      ((i < 160)) || { docker logs "zlab-jobs-node-$n" | tail -20; fail "node $n did not start"; }
      sleep 0.25
    done
  done
}
due_in() {    # one due time, this many seconds from now; the containers use UTC
  DUE=$(sql "SELECT date_trunc('second', now()) + interval '$1 s'")
  CRON=$(sql "SELECT to_char(timestamptz '$DUE' AT TIME ZONE 'UTC', 'FMSS FMMI FMHH24') || ' * * ?'")
}
not_due_yet() { [[ "$(sql "SELECT now() < timestamptz '$DUE'")" == t ]] || fail "the nodes started too slowly"; }
stop_nodes()  { docker rm -f zlab-jobs-node-{1,2,3} >/dev/null 2>&1 || true; }
clean() {
  stop_nodes
  sql "TRUNCATE runs, sent, sent_once, shedlock" >/dev/null
}
quartz_tables() {   # the script drops the tables first, so this also resets them
  docker run --rm --name zlab-jobs-tool "$IMAGE" cat /app/org/quartz/impl/jdbcjobstore/tables_postgres.sql \
    | docker exec -i "$DB" psql -h 127.0.0.1 -U postgres -q >/dev/null 2>&1
}
RUNS="SELECT count(*) FROM runs"
TWICE="SELECT count(*) FROM (SELECT invoice FROM sent GROUP BY invoice HAVING count(*) > 1) d"

docker rm -f "$DB" zlab-jobs-node-{1,2,3} >/dev/null 2>&1 || true
docker network rm "$NET" >/dev/null 2>&1 || true
echo "Building the image (the first time downloads the libraries) ..."
docker build -t "$IMAGE" . >"$LOG" 2>&1 || { tail -30 "$LOG"; exit 1; }
docker network create "$NET" >/dev/null
docker run -d --name "$DB" --network "$NET" -e POSTGRES_PASSWORD=not-a-secret --tmpfs /var/lib/postgresql \
  -v "$PWD/schema.sql:/docker-entrypoint-initdb.d/schema.sql:ro" postgres:18-alpine >/dev/null
for ((i = 0; ; i++)); do
  # Over TCP: the temporary server of the first start only listens on the socket.
  [[ "$(sql "SELECT to_regclass('shedlock') IS NOT NULL" 2>/dev/null)" == t ]] && break
  ((i < 120)) || fail "the database did not start"
  sleep 0.5
done

title "1. Plain @Scheduled, three nodes, one due time"
due_in 12
for n in "${NODES[@]}"; do node "$n" plain -e JOB_STEP_TIME=100ms; done
ready 1 2 3; not_due_yet
wait_for 25 "SELECT now() > timestamptz '$DUE' + interval '3 s'"
expect "runs" 3 "$(sql "$RUNS")"
expect "reminders sent more than once (of 5)" 5 "$(sql "$TWICE")"

title "2. With a lock, but node 3 is 2 seconds late and the job is short"
for at_least in 0s 5s; do
  clean; due_in 12
  node 1 lock -e JOB_STEP_TIME=20ms -e JOB_AT_LEAST=$at_least
  node 2 lock -e JOB_STEP_TIME=20ms -e JOB_AT_LEAST=$at_least
  node 3 lock -e JOB_STEP_TIME=20ms -e JOB_AT_LEAST=$at_least -e JOB_LATE=2s
  ready 1 2 3; not_due_yet
  wait_for 25 "SELECT now() > timestamptz '$DUE' + interval '4 s'"
  [[ $at_least == 0s ]] && want=2 || want=1
  expect "runs with lockAtLeastFor = $at_least" $want "$(sql "$RUNS")"
done

title "3. With a lock that is shorter than the job (lock 3 s, job 5 s, due every 2 s)"
clean; CRON="0/2 * * * * ?"
for n in 1 2; do node "$n" lock -e JOB_AT_MOST=3s; done
OVERLAP="SELECT count(*) > 0 FROM runs a JOIN runs b ON a.id < b.id AND a.node <> b.node AND b.started < coalesce(a.finished, now())"
wait_for 40 "$OVERLAP"
expect "two nodes were running it at the same time" yes yes

title "4. The node dies in the middle of the job (lockAtMostFor = 12 s, due every 2 s)"
clean
for n in "${NODES[@]}"; do node "$n" lock -e JOB_AT_MOST=12s; done
wait_for 40 "SELECT count(*) = 2 FROM sent"
VICTIM=$(sql "SELECT node FROM runs ORDER BY id LIMIT 1")
docker kill "zlab-jobs-$VICTIM" >/dev/null
KILLED=$(sql "SELECT clock_timestamp()")
wait_for 30 "SELECT count(*) > 1 FROM runs"
echo "  $VICTIM killed after 2 of 5 reminders; $(sql "SELECT node FROM runs ORDER BY id OFFSET 1 LIMIT 1") took over"
at_least "seconds until another node ran the job" 5 "$(sql "SELECT round(extract(epoch FROM started - timestamptz '$KILLED')) FROM runs ORDER BY id OFFSET 1 LIMIT 1")"
wait_for 20 "SELECT count(*) >= 7 FROM sent"
stop_nodes
expect "reminders sent twice without a key" 2 "$(sql "SELECT count(*) FROM (SELECT invoice FROM sent WHERE invoice <= 2 GROUP BY invoice HAVING count(*) > 1) d")"
expect "reminders sent with a key (invoice, date)" 5 "$(sql "SELECT count(*) FROM sent_once")"

title "5. Clustered Quartz: one due time, and the node dies in the middle of the job"
clean; quartz_tables; due_in 15
for n in "${NODES[@]}"; do node "$n" quartz; done
ready 1 2 3; not_due_yet
wait_for 25 "SELECT count(*) = 2 FROM sent"
expect "runs" 1 "$(sql "$RUNS")"
VICTIM=$(sql "SELECT node FROM runs")
docker kill "zlab-jobs-$VICTIM" >/dev/null
KILLED=$(sql "SELECT clock_timestamp()")
wait_for 40 "SELECT count(*) = 2 FROM runs"
echo "  $VICTIM killed after 2 of 5 reminders; $(sql "SELECT node || ' started \"' || note || '\"' FROM runs ORDER BY id DESC LIMIT 1") $(sql "SELECT round(extract(epoch FROM started - timestamptz '$KILLED')) FROM runs ORDER BY id DESC LIMIT 1") s later"
wait_for 20 "SELECT count(*) = 7 FROM sent"
expect "reminders sent twice without a key" 2 "$(sql "$TWICE")"

title "6. All nodes are down at the due time"
for profile in plain quartz; do
  clean; due_in 12
  if [[ $profile == quartz ]]; then
    quartz_tables; node 1 quartz -e JOB_STEP_TIME=20ms; ready 1; not_due_yet
    docker stop -t 5 zlab-jobs-node-1 >/dev/null; not_due_yet
  fi
  wait_for 25 "SELECT now() > timestamptz '$DUE' + interval '3 s'"
  if [[ $profile == quartz ]]; then docker start zlab-jobs-node-1 >/dev/null; sleep 6
  else node 1 plain -e JOB_STEP_TIME=20ms; ready 1; sleep 3; fi
  [[ $profile == quartz ]] && want=1 || want=0
  expect "$profile: runs after the restart" $want "$(sql "$RUNS")"
done

title "7. Rolling release: the old version has no ReminderJob class yet"
clean; quartz_tables; due_in 22
node 1 quartz -e JOB_STEP_TIME=20ms        # the new version writes the job and its trigger
ready 1; docker stop -t 5 zlab-jobs-node-1 >/dev/null; not_due_yet
docker run -d --name zlab-jobs-node-2 --hostname node-2 --network "$NET" -e SPRING_PROFILES_ACTIVE=quartz \
  "$IMAGE" sh -c 'rm /app/classes/example/jobs/ReminderJob.class /app/classes/example/jobs/QuartzSchedule.class
                  exec java -XX:TieredStopAtLevel=1 -cp "/app/classes:/app/lib/*" example.jobs.App' >/dev/null
ready 2; not_due_yet
wait_for 30 "SELECT now() > timestamptz '$DUE' + interval '2 s'"
expect "runs" 0 "$(sql "$RUNS")"
expect "state of the trigger" ERROR "$(sql "SELECT trigger_state FROM qrtz_triggers")"
docker start zlab-jobs-node-1 >/dev/null; sleep 6
expect "state after the new version is back" ERROR "$(sql "SELECT trigger_state FROM qrtz_triggers")"

title "8. The two clock changes of 2027 in New York"
docker run --rm --name zlab-jobs-tool "$IMAGE" java -cp '/app/classes:/app/lib/*' example.jobs.App dst

echo; echo "All checks passed."

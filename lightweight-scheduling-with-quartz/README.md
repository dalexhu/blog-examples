# Lightweight scheduling with Quartz

A small Spring Boot application whose jobs live in a PostgreSQL table. `run.sh` works it through HTTP:

1. The table becomes the schedule. One row has a misspelled handler: it is reported, and the others still run.
2. A viewer may not change anything, and a cron expression that is wrong or never due again is refused.
3. Jobs are run once by hand, and the history shows success, failure, node and message.
4. A new cron takes effect without a restart, and a slow job never overlaps with itself.
5. A paused job stays paused after a new cron and after a restart, but can still be run by hand.
6. The application is stopped in the middle of a run, with and without waiting for it.

Where to look:

| File | What it does |
|---|---|
| `schema.sql` | The tables `job` and `job_run` |
| `JobSchedule` | Makes the scheduler follow the table |
| `JobRunner` | The only Quartz job class |
| `RunHistory` | Writes the history |
| `JobController` | List, change, pause, resume, run |
| `JobRulesTest` | Fails the build when another class implements `Job` |

## Requirements

Docker and `curl`. Port 18090 on 127.0.0.1 must be free, or set `PORT`. Two containers run at a time.
The first build downloads the Java libraries. Images: `maven:3.9-eclipse-temurin-21`, `eclipse-temurin:21-jre`, `postgres:18-alpine`.

## Run

```sh
./run.sh
```

It takes about a minute after the first build.

## Expected output (shortened)

```
== 1. The table becomes the schedule
  Job daily-report: 0 0 6 * * ?
  Job typo is NOT scheduled: no handler named dailyReprot
== 2. Who may change it, and what is accepted
  viewer changes a cron                          403
  admin, not a cron expression                   400
== 3. Run once by hand, and the history
  broken-import: FAILED, manual=true, node-1, IllegalStateException: file not found: prices.csv
  daily-report: SUCCESS, manual=true, node-1, orders=42
== 5. Paused stays paused, also after a new cron and a restart
  new runs after a restart                       0
== 6. Stopping the application in the middle of a run
  wait-for-jobs-to-complete-on-shutdown: true    SUCCESS
  the default, false                             RUNNING
  after the next start                           INTERRUPTED
All checks passed.
```

`run.sh` returns a non-zero exit code if a check fails.

## Clean up

`run.sh` removes its containers, network and image when it ends. The base images stay.

This is a demo: the accounts and passwords are fake, and it is written for one node. With several nodes, add a lock in `JobRunner`.

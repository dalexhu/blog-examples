# Scheduled jobs on several nodes

The same small job, "send 5 reminders", on three Spring Boot nodes and one PostgreSQL database.
`run.sh` counts what really happened:

1. Plain `@Scheduled`: every node runs it.
2. With a ShedLock lock and a node that is 2 seconds late: twice without `lockAtLeastFor`, once with it.
3. With a lock shorter than the job: two nodes run it at the same time.
4. The node is killed halfway: another node starts from the beginning after the lock expires. A unique key keeps the reminders from going out twice.
5. Clustered Quartz: one node runs it, and after a kill another node recovers the run.
6. All nodes are down at the due time: `@Scheduled` does not make it up, clustered Quartz does.
7. An old version in a Quartz cluster meets a job class it doesn't have: the trigger goes to `ERROR` and stays there.
8. What Spring's and Quartz's cron parsers do on the two days the clocks change.

## Requirements

Docker, and about 1.5 GB of free memory. At most 4 containers run at a time, and no ports are opened.
The first build downloads the Java libraries. Images: `maven:3.9-eclipse-temurin-21`, `eclipse-temurin:21-jre`, `postgres:18-alpine`.

## Run

```sh
./run.sh
```

It takes about 3 minutes. Which node wins is different every time.

## Expected output (shortened)

```
== 1. Plain @Scheduled, three nodes, one due time
  runs                                                 3
  reminders sent more than once (of 5)                 5
== 2. With a lock, but node 3 is 2 seconds late and the job is short
  runs with lockAtLeastFor = 0s                        2
  runs with lockAtLeastFor = 5s                        1
== 4. The node dies in the middle of the job (lockAtMostFor = 12 s, due every 2 s)
  node-3 killed after 2 of 5 reminders; node-1 took over
  seconds until another node ran the job               11
  reminders sent twice without a key                   2
  reminders sent with a key (invoice, date)            5
== 5. Clustered Quartz: one due time, and the node dies in the middle of the job
  runs                                                 1
  node-1 killed after 2 of 5 reminders; node-2 started "quartz, recovered" 8 s later
== 6. All nodes are down at the due time
  plain: runs after the restart                        0
  quartz: runs after the restart                       1
All checks passed.
```

`run.sh` returns a non-zero exit code if a check fails. "The nodes started too slowly" means the
machine is busy: raise the numbers after `due_in`.

## Clean up

`run.sh` removes its containers, network and image when it ends. The base images stay.

The times are kept very short for the demo, and the password is fake. Don't copy the settings as they are.

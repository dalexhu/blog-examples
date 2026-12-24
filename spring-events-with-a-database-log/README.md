# Spring events with a database table behind them

A small Spring Boot app and MySQL. Events are written in the same transaction as the business data, with one row per handler. The script kills the app at awkward moments and shows what is lost, what is picked up again, and what can happen twice.

**Needs:** Docker, about 1.5 GB of memory, internet access for the images and the Maven libraries. Takes about a minute after the images are pulled.

```bash
./run.sh
```

Expected output (shortened; the numbers for the plain `SELECT` vary):

```
1. The order is rolled back
   @EventListener:              orders 0, mails 1
   @TransactionalEventListener: orders 0, mails 0

2. The process dies right after the commit, then starts again
   @TransactionalEventListener: orders 1, mails 0
   with the table, before:      orders 1, mails 0, waiting runs 2
   with the table, after:       orders 1, mails 1, waiting runs 0

3. The mail server is down: three attempts, then it waits for a person
   ... mail-invoice is DEAD after 3 attempts, the other two are DONE and not repeated

4. Node a dies inside a handler, before the commit
   reserve-stock started 2 times, stock went down by 1
   the same right after sending the mail: mails 2

5. Node a is only slow, and node b takes over its claim
   log: a lost its claim on reserve-stock, rolled back
   reserve-stock started 2 times, stock went down by 1

6. Two nodes, 200 orders, 600 runs
   plain SELECT          : started 1435 times, more than once 435, by a 713, by b 722
   FOR UPDATE SKIP LOCKED: started 600 times, more than once 0, by a 299, by b 301

7. Clean up what is done (here: at once, normally after some weeks)
   events left: 1 (the one with a run that is not DONE)
```

| File | What it does |
|---|---|
| `EventLog.java` | Writes the event and its runs in the caller's transaction |
| `Worker.java` | Claims due runs, runs them, records the result, retries |
| `Shop.java` | The orders and three handlers |
| `PlainWay.java` | The same with ordinary Spring listeners |
| `Demo.java` | One mode per step of `run.sh` |

The containers, the volume and the network (`zlab-evt-*`) are removed at the end, also after an error. The password is for this demo only, and the short lease and retry times are too.

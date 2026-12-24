# Getting a dropped table back from a delayed replica

Starts a MySQL source and a replica with a delay, drops a table on the source, and recovers it as it was right before the mistake. It also shows two traps: `UNTIL` does nothing while the delay applies, and a restart with the delay left at 0 runs the mistake.

**Needs:** Docker, about 1 GB of memory. Takes about a minute after the image is pulled.

```bash
./run.sh
```

Expected output:

```
1. replica in sync, then delayed:        table exists 2000 rows
2. dropped on the source, replica has:   table exists 2000 rows
3. UNTIL alone, after 10 s:              table exists 2000 rows
4. with the delay at 0:                  table exists 2500 rows
5. copied back beside the live database: 2500 rows
6. restart with the delay restored:      table exists 2500 rows
7. restart with the delay left at 0:     NO TABLE
```

`IMG=mysql:9.7 ./run.sh` uses another version. The containers (`demo-delayed-*`) are removed at the end, also after an error. The passwords are for this demo only.

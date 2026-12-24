# MySQL 5.7 without GTIDs, into Group Replication, then CDC

```
5.7 (no GTID) --channel--> 8.4 group (3 members) --> 8.4 replica --Debezium--> 9.7
```

The script shows:

1. the group member assigning GTIDs to the old server's transactions;
2. a planned switch of the primary being refused while the channel runs, and moving the channel by hand;
3. Debezium moving to another server with the same offsets;
4. a new column upstream stopping the sink until the target table has it.

**Needs:** Docker, about 5 GB of memory. MySQL 5.7 has no arm64 image, so it runs under emulation on Apple silicon. Takes about two minutes after the images are pulled.

```bash
./run.sh
```

Every `target [...] wanted [...]` line should show the same list twice. The containers, volumes and network (`demo-cdc-*`) are removed at the end. The passwords are for this demo only.

Replicating directly from 5.7 to 8.4 is not officially supported by MySQL. Test with your own data before relying on it.

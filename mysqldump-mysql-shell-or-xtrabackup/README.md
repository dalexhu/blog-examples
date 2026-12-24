# mysqldump, MySQL Shell or XtraBackup

Runs the three backup tools against the same made-up MySQL 8.4 data (two tables of 2 million rows and one of 100,000, about 1 GB on disk) and shows:

- how long each backup and each restore takes, and how big the files are
- what bringing back a single table takes
- what happens when an index is added while a backup is running
- an incremental XtraBackup, taken and restored
- that a backup from any of them can be rolled forward with the binlog to the moment before a mistake

Every restore is checked: the table checksums must match the source.

## Requirements

Docker with 4 CPUs and about 10 GB of free memory and 10 GB of disk, and Bash. The images `mysql:8.4.10` (it includes MySQL Shell) and `percona/percona-xtrabackup:8.4.0-8.1` are pulled if missing. The passwords in the script are examples. No ports are published.

## Run

```
./run.sh all
```

One round takes about six minutes. Everything it created is removed at the end, also after an error. Timings are written to `results.tsv`.

To repeat only the timing, run the steps one by one and finish with `down`:

```
./run.sh up
./run.sh data
for i in 1 2 3; do ./run.sh bench $i; done
./run.sh summary     # the median of each step
./run.sh down
```

`THREADS=8 CPUS=8 ./run.sh all` changes the number of threads and the CPU limit per container.

## Expected output

The times depend on your machine; the order of the results is the point. Look for:

- `data identical` after every restore
- with mysqldump, `ADD INDEX finished while mysqldump was running`, exit codes `0 0`, and then `ERROR 1061 ... Duplicate key name` when the binlog is replayed on top of that dump
- with MySQL Shell and XtraBackup, `ALTER: ERROR 1205` (the DDL waits), while writes are `ok`; with `--lock-ddl=REDUCED`, `ALTER: done during the backup`

## Limits

All data fits in memory and the disk is a fast local one, so this is not a prediction for a large database. Measure with your own data.

## Clean up

`./run.sh down` removes the containers, volumes and network, all named `zlab-bak-*`. Set `PREFIX` to use other names. `results.tsv` stays.

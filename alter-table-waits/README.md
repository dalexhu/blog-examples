# A small ALTER TABLE that stops everybody

One connection leaves a transaction open, a second one runs `ALTER TABLE`, and a
third one only wants to read. The script does this in MySQL and PostgreSQL, with
the default settings and with a limit for the wait. It takes about 40 seconds.

## Requirements

Docker, and bash on your computer.

## Run

    ./run.sh

## Expected output

    MySQL, lock_wait_timeout by default                 31536000 s
    PostgreSQL, lock_timeout by default                 0
    == an open transaction has read the table, then ALTER TABLE, then a new SELECT
    MySQL: the SELECT                                   ERROR 1205 (HY000): Lock wait timeout exceeded
    PostgreSQL: the SELECT                              ERROR:  canceling statement due to lock timeout
    == the same, ALTER TABLE gives up after 1 s
    MySQL: ALTER TABLE                                  ERROR 1205 (HY000): Lock wait timeout exceeded
    MySQL: the SELECT                                   works
    PostgreSQL: ALTER TABLE                             ERROR:  canceling statement due to lock timeout
    PostgreSQL: the SELECT                              works
    == the first one reads without a transaction
    MySQL: ALTER TABLE                                  works
    == what MySQL shows while everybody waits
    Sleep
    Query | Waiting for table metadata lock | ALTER TABLE orders ADD a INT, ALGORITHM=INSTANT
    Query | Waiting for table metadata lock | SELECT note FROM orders WHERE id = 2
    == the connection that holds the lock, and what it ran
    Sleep | SELECT * FROM orders

## Clean up

The containers and their volumes are removed when the script ends. The images
`mysql:8.4` and `postgres:17-alpine` stay.

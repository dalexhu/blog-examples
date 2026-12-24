# Checking a table that CDC copied

Two schemas in one MySQL play the source and the target. The script breaks the
copy in ways that raise no error, and finds the rows again:

- one insert, one delete and one update are lost: the row counts still match
- `compare.sh` compares 16 buckets, then only reads the rows of those that differ
- replaying the missing part twice by primary key does no harm
- an old event that arrives late does
- time zones, character sets, NULL and separators are made comparable first

`compare.sh` exits with 0 when both sides are identical, 1 when they differ and 2
when the check itself failed.

## Requirements

Docker. No port is opened.

## Run

    ./run.sh

It takes about 10 seconds once the image is there. To test `compare.sh` with small
tables, such as empty ones, separators inside values and failing queries:

    ./test.sh

## Expected output

    == right after the copy
       rows: source 20000, target 20000
       identical
    == one insert, one delete and one update never arrived
       rows: source 20000, target 20000
       3 of 16 buckets differ, 3758 rows read again
         id 500 only in the target
         id 777 different
         id 20001 missing in the target
    == replay the missing part, twice, by primary key
       identical
    == an old event arrives again after a newer one
       1 of 16 buckets differ, 1238 rows read again
         id 777 different
    == the same moment, read in two time zones
       source 2026-06-01 12:01:00
       target 2026-06-01 05:01:00
       identical
    == NULL turned into an empty string
       1 of 16 buckets differ, 1241 rows read again
         id 14 different

A checksum per bucket is a sum of CRC32 values. That finds accidents, not
somebody who tampers with the data on purpose. For tables that really matter, make
the last check column by column. Each check reads the whole table:
run it on a replica, and not at the busiest time of day.

## Clean up

The container is removed when the script ends. The image `mysql:8.4` stays.

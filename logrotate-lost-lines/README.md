# What happens to log lines during rotation

A program writes numbered lines while `logrotate` runs, so every lost line can be
counted. Also shows how `size`, `maxsize` and `daily` combine, and what happens to
a deleted log that is still open. The line counts differ on every run.

## Requirements

Docker, and access to the Alpine package mirror.

## Run

    ./run.sh

## Expected output

    logrotate 3.21.0
    == rename only, the program is not told
       lines lost: 0 of 2041307
       app.log: 0 KB, 0 KB on disk
       app.log.1: 24829 KB, 24832 KB on disk
    == rename and compress, the program is not told
       lines lost: 885458 of 2071044
       app.log: 0 KB, 0 KB on disk
       app.log.1.gz: 2737 KB, 2740 KB on disk
    == copytruncate
       lines lost: 14302 of 2086937
       app.log: 13224 KB, 13228 KB on disk
       app.log.1: 12003 KB, 12004 KB on disk
    == copytruncate, file not opened for appending
       lines lost: 22853 of 2149115
       app.log: 26198 KB, 13140 KB on disk
       app.log.1: 12771 KB, 12772 KB on disk
    == rename, then SIGHUP
       lines lost: 0 of 2108209
       app.log: 13388 KB, 13392 KB on disk
       app.log.1: 12290 KB, 12292 KB on disk
    == rename, SIGHUP, compress at once
       lines lost: 0 of 2088513
       app.log: 13110 KB, 13112 KB on disk
       app.log.1.gz: 2437 KB, 2440 KB on disk
    == is it rotated? (the limit is 50M)
                                 small, 3 days old   60 MB, rotated today
       daily                     yes                 no
       daily, size 50M           no                  yes
       size 50M, daily           yes                 no
       daily, maxsize 50M        yes                 yes
    == deleting a 300 MB log file that is still open
       before:                 300 MB used
       after rm:               300 MB used, ls shows 0 files, /proc/PID/fd shows 1 deleted file
       after the program ends: 0 MB used

## Clean up

The container is removed when the script ends. The image `alpine:3.22`
stays.

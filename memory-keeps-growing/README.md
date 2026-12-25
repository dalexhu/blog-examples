# Four programs whose memory grows

Each program does the same work three times. The script shows what kind of memory grows,
rounded to 50 MB, and then runs them again with a limit.

## Requirements

Docker with cgroup v2 and about 1.5 GB of free memory, and bash on your computer.

## Run

    ./run.sh

## Expected output

    MB                                 container      anon      file     shmem
    reads files, round 1                     100         0       100         0
    reads files, round 2                     200         0       200         0
    reads files, round 3                     300         0       300         0
    writes files to /dev/shm, round 1        100         0       100       100
    writes files to /dev/shm, round 2        200         0       200       200
    writes files to /dev/shm, round 3        300         0       300       300
    frees its memory, round 1                100       100         0         0
    frees its memory, round 2                100       100         0         0
    frees its memory, round 3                100       100         0         0
      after malloc_trim                        0         0         0         0
    forgets to free, round 1                 100       100         0         0
    forgets to free, round 2                 200       200         0         0
    forgets to free, round 3                 300       300         0         0
    == the same programs with a limit of 150 MB
    cache: finished
    shm: killed, exit code 137
    kept: finished
    leak: killed, exit code 137

## Clean up

The containers are removed when the script ends. The image `python:3.12-slim` stays.

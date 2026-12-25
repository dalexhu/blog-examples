# Four programs whose memory grows

Each program does the same work three times. The script shows what kind of memory grows,
rounded to 50 MB, and then runs them again with a limit and asks Docker whether
it was the limit that killed them.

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
    == the same programs with a limit of 150 MB and no swap
    cache: exit code 0, OOMKilled false
    shm: exit code 137, OOMKilled true
    kept: exit code 0, OOMKilled false
    leak: exit code 137, OOMKilled true
    == a program that uses no memory, stopped with docker kill
    sleep: exit code 137, OOMKilled false

## Clean up

The containers are removed when the script ends. The image `python:3.12-slim` stays.

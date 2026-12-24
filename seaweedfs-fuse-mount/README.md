# SeaweedFS as a directory: what `weed mount` does and does not do

One SeaweedFS cluster and two clients that mount the same bucket directory with FUSE.
`run.sh` walks through the behaviour that matters when an application keeps its files there:

1. a file written on one mount is readable on the other and over HTTP
2. a file that is still open is incomplete for everyone else
3. two mounts writing the same file, and `flock` across mounts, with the defaults
4. the same with `-dlm` on both mounts
5. the server goes away: operations hang; after it returns, waiting writes complete or return an error
6. the mount process dies: files land in the empty directory below, unless that directory is read-only

## Requirements

- Docker with Compose v2, and a Linux kernel with FUSE (`/dev/fuse`). Tested on OrbStack, arm64, kernel 7.2,
  with SeaweedFS 4.59. The client containers get `/dev/fuse` and `SYS_ADMIN`.
- No port is published. There is no authentication, so do not reuse this file for a real service.

## Run

```bash
./run.sh
```

It takes about two minutes. `SFS_IMAGE=chrislusf/seaweedfs:<version> ./run.sh` tests another version.

## Expected output

Every check says `ok`. Steps 3 and 4 print counts instead of checks, because they differ from run to run.
In step 5 the number of `note` lines (writes that returned an error) differs too.

```
== 3. two mounts, the same file, no coordination (the default)
400 lines appended, 0 reported an error, 400 are in the file
flock: m2 gets the lock that m1 holds

== 4. the same with -dlm on both mounts
400 lines appended, 0 reported an error, 395 are in the file
flock: m2 is refused
```

On 4.59, eight runs with `-dlm` each lost between 3 and 13 of the 400 lines; the default lost none.
Two mounts overwriting the same file at the same moment is a different case: with the defaults, one of them
sometimes gets an I/O error. Do not build on either mode without testing your own access pattern.

## Clean up

`run.sh` removes its containers, network and volume. After `KEEP=1 ./run.sh`, or an interrupted run:

```bash
docker compose down -v
```

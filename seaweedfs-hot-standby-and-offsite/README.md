# SeaweedFS hot standby with `filer.sync`

Two independent SeaweedFS clusters, `a` (primary) and `b` (standby), with one `filer.sync` between them.
`run.sh` shows:

1. one-way sync from `a` to `b`
2. a delete is copied too, so the standby is not a backup
3. S3 identities and path rules live outside `/buckets` and are not copied
4. how to change from one way to both ways without replaying the old history of `b` into `a`
5. `a` is killed, `b` takes the writes
6. `a` returns and catches up before it is used again
7. `weed filer.sync.verify` finds a file that the sync never noticed, and writing it again fixes it

## Requirements

Docker with Compose v2. No port is published. There is no authentication and the S3 key is a fake one, so do not
reuse this file for a real service. Tested with SeaweedFS 4.59.

## Run

```bash
./run.sh
```

It takes about three minutes, one of them waiting for the sync to save its position.
`SFS_IMAGE=chrislusf/seaweedfs:<version> ./run.sh` tests another version.

To see what happens without the start time in step 4:

```bash
NOSEED=1 ./run.sh
```

It stops after step 4 and prints `docs/1.txt on a: 404`: an old delete on `b` has removed a good file on `a`.

## Expected output

Every check says `ok`. The interesting part is the end:

```
== 7. compare both sides
docs/late.txt on a: 200, on b: 404
[MISSING]       /buckets/docs/late.txt (size=15, etag=0018ba8574cd40a4cffa5093286332b1)
  Total errors:         1
write the missing file once more on a, then compare again
ok    a's last write reaches b
ok    no difference left
```

## Clean up

`run.sh` removes its containers, network and volumes. After `KEEP=1 ./run.sh`, or an interrupted run:

```bash
docker compose down -v
```

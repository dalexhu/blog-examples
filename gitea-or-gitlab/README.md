# Gitea or GitLab: measurements and a read-only mirror

Two scripts, both run in throwaway Docker containers with made-up data.

| Script | What it shows |
|---|---|
| `mirror.sh` | Two Gitea servers, one mirroring the other: what a pull mirror copies, what it leaves out, and that it still serves clones when the source is down |
| `measure.sh gitea` or `measure.sh gitlab` | Image size, time until the sign-in page answers, and idle memory of a fresh, empty instance |

## Requirements

- Docker, bash, curl and perl (macOS and most Linux systems have the last three)
- For `measure.sh gitlab`: about 4 GB of disk, 8 GB of memory for Docker, and at least 4 CPU cores

## Run

```bash
./mirror.sh            # under a minute once the image is there
./measure.sh gitea     # about 2 minutes
./measure.sh gitlab    # about 15 minutes, most of it waiting for an idle reading
```

`measure.sh` uses port 13080 on 127.0.0.1; set `PORT` to change it. `IMAGE`, `CPUS`, `MEMORY` and `IDLE` can be set the same way.

## Expected output of mirror.sh

The commit hashes differ on every run. What matters is which ones are equal.

```
1. mirrored      source 136a5167f2  mirror 136a5167f2
2. issues        source 1           mirror 0
3. new commit    source d885053cee  mirror 136a5167f2   <- behind
4. after a sync  source d885053cee  mirror d885053cee
5. push refused  remote: mirror repository is read-only
6. source stopped, clone from the mirror has 2 commits and tag v1
```

## Notes on measure.sh

- The container is limited to 4 cores, because GitLab starts more processes on machines with more cores.
- If `image` and `docker` show different architectures, the image runs under emulation and the times mean nothing.
- An empty instance says nothing about behaviour under load.

## Clean up

Both scripts remove their containers, volumes and networks (all named `zlab-git-*`) when they end, also after an error or Ctrl-C. The images stay; remove them with `docker rmi` if you don't need them.

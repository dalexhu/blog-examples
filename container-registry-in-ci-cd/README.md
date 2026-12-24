# A container registry in CI/CD

One script with a plain registry container and a made-up image. It shows:

1. Build once, for two architectures, and give the same image a second and third tag
2. A tag that moves, next to a digest that doesn't
3. Rollback to an earlier image without building
4. Layer cache in the registry: a new build machine with no cache, with `mode=min` and with `mode=max`
5. Deleting tags against really freeing disk, and what happens to a running container
6. The registry stopped: which containers still start

## Requirements

- Docker with buildx, bash, curl and perl
- About 1 GB of memory and disk
- Internet access for the base images

## Run

```bash
./run.sh      # about 70 seconds
```

It uses port 15000 on 127.0.0.1; set `PORT` to change it. The build gets its own buildx builder, `zlab-build-builder`; your other builders are not touched.

## Expected output

Digests differ on every run.

```
== 1. Build once, two tags
build and push: 14.5 s
test-0001    sha256:a271fdd8ec37
test-latest  sha256:a271fdd8ec37
prod-0001    sha256:a271fdd8ec37   <- not rebuilt

== 2. A tag that moves
node with test-latest:            v1
v2 pushed, test-latest is now     sha256:602d331935cf
same node, same tag:              v1   <- already had an image with that name
a node that pulls:                v2
any node, by the digest of v1:    v1

== 4. Layer cache on a second build machine (only version.txt changed)
empty builder, no cache:          15.2 s
empty builder, cache mode=min:    16.0 s
empty builder, cache mode=max:    4.8 s

== 5. Deleting is not freeing
disk before:                      66 MB
disk after deleting the tags:     66 MB
after garbage-collect:            66 MB
... with --delete-untagged:       46 MB
container on v2 still running:    v2
v2 on a node without the image:   unknown blob
v5, not deleted, both platforms:  amd64 ok  arm64 ok
v1 deleted by digest, tags left:  {"name":"app","tags":["test-0005"]}   <- both names went

== 6. Registry down
image already on the node:        v5
same, with pull policy "always":  connection refused
```

The slow build steps are `sleep` commands, so the cache times show which steps ran, not how fast your builds would be.

## The older registry

```bash
IMAGE=registry:2 ./run.sh
```

With 2.8.3, deleting by tag name is refused (HTTP 400), and `--delete-untagged` breaks multi-architecture images **that still have a tag**: step 5 prints `BROKEN` for both platforms. With 3.1.5 they survive.

## Clean up

The script removes its container, volume, network, builder and the images it pulled from its own registry when it ends, also after an error or Ctrl-C. The base images stay.

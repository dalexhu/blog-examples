# Nexus as a caching proxy for Maven and npm

Two scripts, both run in throwaway Docker containers with made-up projects.

| Script | What it shows |
|---|---|
| `run.sh` | Build times without a proxy, through a filled proxy, and with a filled local cache; the same with the internet 100 ms further away; builds with the upstream cut off; builds with Nexus stopped |
| `traps.sh` | A project `.npmrc` that wins over the user's, a lockfile that remembers the proxy, a `<repository>` in a pom, and a private npm package that loses to a public one of the same name |

The builds that go through Nexus run on a Docker network without internet access, so whatever arrives there came through Nexus.

## Requirements

- Docker, bash, and about 5 GB of memory and 3 GB of disk for it
- Internet access

## Run

```bash
./run.sh      # about 6 minutes; ROUNDS=1 for a shorter run
./traps.sh    # about 2 minutes
```

No host port is used.

## Which Nexus

The default is 3.76.1, the last version before Community Edition. It is old and only meant for this offline-style demo; don't deploy it. Its image is amd64 only, so on an ARM machine it runs under emulation and Nexus is slower than it would be.

Newer versions store nothing until you accept Sonatype's licence agreement. Read it first, then:

```bash
IMAGE=sonatype/nexus3:3.99.2 NEXUS_ACCEPT_EULA=yes ./run.sh
```

Without `NEXUS_ACCEPT_EULA=yes` the scripts stop at that point. I have only tested up to that stop.

## Expected output of run.sh

From a fast connection and a busy 16-core ARM machine. Your seconds will differ; compare the rows. The second and third rounds are left out here.

```
                                                    mvn     npm-ci     vite
empty Nexus, empty local cache                     32.1       27.2      0.6
(filling the local cache)                           4.7        1.0      0.7
no proxy, empty local cache                         8.0        0.9      0.6
filled Nexus, empty local cache                     4.2        2.2      0.6
filled local cache                                  1.8        0.6      0.6
no proxy, internet 100 ms further away             39.5        2.0      0.6

== Upstream cut off: Nexus can no longer reach the internet
same builds, empty local cache                      3.5        0.9      0.5
a package nobody asked for before:
npm error code E404

== Nexus itself stopped
filled local cache                                  1.6        0.6      0.5
empty local cache, mvn: Non-resolvable parent POM
```

## Expected output of traps.sh, last part

```
== 4. Our own 'ms' 2.0.99 is in npm-hosted; npmjs has a public one up to 2.1.3
hosted before proxy      >=2.0.0: 2.1.3 PUBLIC   ^2.0.99: 2.1.3 PUBLIC   ^2.1.0: 2.1.3 PUBLIC
proxy before hosted      >=2.0.0: 2.1.3 PUBLIC   ^2.0.99: 2.1.3 PUBLIC   ^2.1.0: 2.1.3 PUBLIC
proxy first, but blocked >=2.0.0: 2.0.99 ours    ^2.0.99: 2.0.99 ours    ^2.1.0: ETARGET
```

"Blocked" is a routing rule on the proxy repository that never asks npmjs for that name.

## Clean up

Both scripts remove their containers, volumes and networks (all named `zlab-build-*`) when they end, also after an error or Ctrl-C. The images stay; remove them with `docker rmi` if you don't need them.

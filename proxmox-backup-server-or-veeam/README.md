# Proxmox Backup Server in a container: deduplication, keys, and one bad chunk

Runs Proxmox Backup Server and its client in one container, for a demo only (not a supported way to run it). It backs up a made-up disk twice with client-side encryption, restores it with the right and a wrong key, then damages one stored chunk and verifies.

**Needs:** Docker able to run `linux/amd64` images (emulation on Apple silicon works), about 1 GB of memory and 2 GB of disk, and internet access to the Proxmox repository. The first run takes about two minutes, mostly the build.

```bash
./run.sh
```

Expected output (the important lines; times and IDs vary):

```
disk.img: had to backup 304 MiB of 400 MiB ...
store: 301 MiB
disk.img: had to backup 4 MiB of 400 MiB ...
store: 305 MiB
with the key: identical
with another key: Error: wrong key - ...
verify before: ok
snapshots still listed: 2
verify after: FAILED
```

Both backups fail verification, because they share the damaged chunk.

**Clean up:** the script removes the container and the image, also after an error. The password is for this demo only.

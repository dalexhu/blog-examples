# Converting a VMware disk that has a snapshot

Creates a VMware disk, takes a snapshot, changes the data, and converts both files with `qemu-img`. Converting the base disk alone succeeds but gives you the old data. Also shows that a flat disk needs both of its files. The disks are created by `qemu-img`, not by a real ESXi host.

**Needs:** Docker, and internet access to install `qemu-img` in the container. Takes a few seconds.

```bash
./run.sh
```

Expected output (the important lines):

```
base disk: exit code 0
snapshot disk: exit code 0
from-base.qcow2: OLD data
from-snap.qcow2: current data
Images are identical.
Content mismatch at offset 0!
qemu-img: Could not open 'moved/flat.vmdk': ... No such file or directory
```

**Clean up:** nothing to do, the container removes itself. The `alpine:3.21` image stays.

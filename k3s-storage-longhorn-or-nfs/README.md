# Local volumes and NFS in k3s when something fails

One NFS server, one k3s server and two workers in Docker. The same small program
runs once on a local volume and once on NFS. It shows that:

- the size in a claim does not limit a local volume (10Mi asked for, 50 MB written)
- when NFS cannot be reached, the program hangs and Kubernetes still says Running
- when a node is lost, the program on the local volume stays Pending, and the one
  on NFS starts on the other node
- if the lost node is in fact still running, both copies write to the same NFS
  file, although the volume is declared ReadWriteOnce

Longhorn is not part of this example. It needs iSCSI and real nodes.

## Requirements

Docker with privileged containers, a Docker host kernel with NFS client and server
support (OrbStack on a Mac works; others were not tested), about 4 GB of free memory,
internet access. No port is opened on the host.

## Run

    ./run.sh

It takes about three minutes.

## Expected output

The names and exact seconds differ:

    == the size in a claim: 10Mi asked for, 50 MB written to the local volume
      50.0M
    == the NFS server cannot be reached for 15 seconds
      longest gap between two writes: 17 s
      pod: Running, restarts 0
    == w1 loses the cluster network, but keeps running and still reaches NFS
      the NFS program runs on w2 after 58 s
      on-local-...  Pending on <none>
      on-nfs-...    Running on w2
      who wrote to the NFS file in the last lines:
       5  <pod on w2>
       5  <pod on w1>

The eviction delay is shortened from the default 300 seconds to 5.

## Clean up

The script removes everything when it ends, also after an error. If it was killed:

    docker rm -fv zlab-k3s-w1 zlab-k3s-w2 zlab-k3s-server zlab-k3s-nfs
    docker volume rm zlab-k3s-export; docker network rm zlab-k3s-storage

Remove the workers before the NFS server, or unmounting may hang.

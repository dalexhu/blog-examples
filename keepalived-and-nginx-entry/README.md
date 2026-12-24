# keepalived + nginx: how long is the gap?

Two containers run nginx and keepalived and share one virtual address. A third
one asks that address for a page every 100 ms, on a new connection each time.
The script breaks things and prints how long nobody answered. It shows:

- a clean stop of keepalived, then a restart, with `preempt` and `nopreempt`
- nginx killed, when a failed check means FAULT, and when it lowers the priority
- why a lowered priority and `nopreempt` do not go together
- a planned move with a maintenance switch
- a node cut off from the network
- a health check that depends on the shared backend, and so fails on both nodes
- a split brain: one node stops hearing the other
- what happens to connections that are already open

## Requirements

Docker, and internet access for the image and packages. The two nodes get the
capabilities `NET_ADMIN` and `NET_RAW`. No port is opened on the host. The
network uses 192.0.2.0/24, a range reserved for documentation. Tested on an
arm64 Mac with nginx 1.30 and keepalived 2.3.4.

## Run

    ./run.sh                  # everything, about two and a half minutes
    ./run.sh clean split      # only some: clean crash planned cutoff deep split open

## Expected output

    keepalived stopped cleanly (preempt)       answered by a -> b; failed 6 of 38; longest silence 0.7 s
      started again (preempt)                  answered by b -> a; failed 0 of 78; longest silence 0.1 s
    keepalived stopped cleanly (nopreempt)     answered by a -> b; failed 6 of 35; longest silence 0.7 s
      started again (nopreempt)                answered by b; failed 0 of 76; longest silence 0.1 s
    nginx killed, failed check = FAULT         answered by a -> b; failed 17 of 71; longest silence 1.8 s
    nginx killed, failed check = priority -20  answered by a -> b; failed 42 of 95; longest silence 4.4 s
    nginx killed, priority -20 AND nopreempt   answered by a; failed 89 of 90; longest silence 9.0 s  STILL DOWN
    maintenance switch, priority -20           answered by a -> b; failed 0 of 82; longest silence 0.3 s
    node cut off from the network              answered by a -> b; failed 30 of 63; longest silence 3.2 s
    backend down, check goes through to it     answered by a; failed 41 of 63; longest silence 4.8 s  STILL DOWN
    split brain                                answered by a; failed 0 of 74; longest silence 0.1 s
      a holds the address: yes, b holds the address: yes
      different MAC addresses answering for it: 2
    open connection: first answer from a
    open connection: second request fails with ConnectionResetError
    download: TimeoutError after 6 s of silence, 420 KB of 20971 KB

The times vary by a second or so between runs.

## Notes

- All nodes are containers on one computer, joined by a software bridge. There
  is no real switch, so the time a switch or router needs to learn the new place
  of the address is not measured.
- `start-vrrp.sh` writes the keepalived configuration. The nodes use unicast and
  no VRRP authentication.
- `weight 0` means a failed check puts the node in FAULT. `weight -20` takes 20
  off its priority (110 for a, 100 for b).

## Clean up

The script removes its containers and network when it ends, also after an error.
The image `zlab-vip-node` stays, so the next run starts faster:

    docker rmi zlab-vip-node

If the script was killed:

    docker rm -fv zlab-vip-a zlab-vip-b zlab-vip-client; docker network rm zlab-vip-net

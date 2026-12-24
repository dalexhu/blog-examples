# How many k3s servers can stop?

Starts a k3s cluster with embedded etcd in Docker and stops servers one by one.
It shows that:

- with two servers, stopping one already stops the control plane
- with three, one may stop, but not two
- pods that are already running keep answering in every case

## Requirements

Docker with privileged containers, about 4 GB of free memory, internet access
for the images. No port is opened on the host. Tested on an arm64 Mac.

## Run

    ./run.sh

It takes about two and a half minutes.

## Expected output

    2 servers, all running              API accepts changes: yes  running pod answers: yes
    2 servers, 1 stopped                API accepts changes: NO   running pod answers: yes
    3 servers, all running              API accepts changes: yes  running pod answers: yes
    3 servers, 1 stopped                API accepts changes: yes  running pod answers: yes
    3 servers, 2 stopped                API accepts changes: NO   running pod answers: yes

## Notes

All "machines" are containers on one computer, so this shows the majority rule,
not real availability. `node.sh` restarts k3s when it exits, as systemd does on
a normal installation. The token in the script is only an example.

## Clean up

The script removes its containers and network when it ends, also after an error.
If it was killed:

    docker rm -fv zlab-k3s-s1 zlab-k3s-s2 zlab-k3s-s3; docker network rm zlab-k3s-quorum

# Several disks on one qcow2 base image

Creates two 32 GiB disks that share one base image, then shows a snapshot, a
standalone copy, and what happens when the base image is replaced while the disks
still depend on it: they silently read a mix of old and new data, and
`qemu-img check` finds nothing wrong.

## Requirements

Docker, and access to the Alpine package mirror. No virtual machine is started.

## Run

    ./run.sh

## Expected output

    == two nodes, 32 GiB each, on one base
       base 101.9 MiB, node01 0.2 MiB, node02 0.2 MiB
       node01 reads its own change: yes; node02 still reads the base: yes
    == snapshot and roll back
       back to the state of the snapshot: yes
    == a copy that needs no base
       standalone 401.3 MiB, compressed 100.9 MiB
       Images are identical. Snapshots in the copy: 0
    == somebody replaces the base with a newer image
       node02 now reads the new base: yes
       node01 reads its own block: yes, and new data right next to it: yes
       qemu-img check: No errors were found on the image.
       the standalone copy is not affected: yes
    == point the nodes back at the right base
       node02 reads the old base again: yes
    == two writers on one disk
       qemu-io: can't open device node01.qcow2: Failed to get "write" lock

Sizes differ a little from run to run.

## Clean up

The container and all disks are removed when the script ends. The image
`alpine:3.22` stays.

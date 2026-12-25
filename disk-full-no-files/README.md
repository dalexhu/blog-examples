# When df and du disagree

Five small file systems in memory: a deleted file that is still open, files hidden
under a mount point, no inodes left, hard links, and a file with holes. The script
compares `df` and `du` for them.

## Requirements

Docker. The container gets the right to mount file systems (`SYS_ADMIN`). It only
mounts file systems in memory, and your own disks are not used.

## Run

    ./run.sh

## Expected output

    == a deleted file that a program still has open
    before                            df 80M   du 80M
    after rm                          df 80M   du 0M
    found: process tail has /data/app.log (deleted)
    after the program ended           df 0M    du 0M
    emptied through /proc instead     df 0M    du 0M
    == emptying the file instead
    after : > app.log                 df 0M    du 0M
    == files below a mount point
    something is mounted on backup    df 60M   du 0M
    found through a second mount: 60M in backup
    == no inodes left
    No space left on device
    after 999 empty files             df 0M    du 0M
    inodes: 1000 in all, 0 free
    == du and hard links, ls and holes
    du mon tue:      30 0
    du tue:          30
    a 1 GB disk.img: ls 1024M, du 0M

## Clean up

The container and its file systems are gone when the script ends. The image
`debian:13-slim` stays.

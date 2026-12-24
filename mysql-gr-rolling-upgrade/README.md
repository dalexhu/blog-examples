# Rolling upgrade of a MySQL Group Replication cluster

Three members go from 8.4.7 to 8.4.10 one at a time. The script shows that an upgraded member can't become the primary while an old one is left, lets the old primary leave the group, switches back once all versions match, and puts one member back on the old version.

**Needs:** Docker, about 3 GB of memory. Takes one to two minutes after the images are pulled.

```bash
./run.sh
OLD=mysql:8.4.7 NEW=mysql:8.4.10 ./run.sh   # the defaults
```

Look for `ERROR 3910 ... not the lowest version in the group` (expected) and three identical checksums at the end. The containers, volumes and network (`demo-gr-*`) are removed at the end. The passwords are for this demo only.

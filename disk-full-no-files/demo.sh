set -eu
disk() { umount /data 2>/dev/null || true; mkdir -p /data; mount -t tmpfs -o "${1:-size=100m}" tmpfs /data; }
look() { printf '%-34sdf %-6sdu %s\n' "$1" "$(df -m --output=used /data | tail -1 | tr -d ' ')M" "$(du -smx /data | cut -f1)M"; }
fill() { head -c "$2" /dev/zero > "$1"; }

echo '== a deleted file that a program still has open'
disk; fill /data/app.log 80M
tail -f /data/app.log >/dev/null & pid=$!
sleep 0.3; look 'before'
rm /data/app.log; look 'after rm'
for f in /proc/[0-9]*/fd/*; do t=$(readlink "$f" 2>/dev/null) || continue
  case $t in /data/*'(deleted)') echo "found: process $(cat "/proc/$(echo "$f" | cut -d/ -f3)/comm") has $t";; esac; done
kill $pid; wait $pid 2>/dev/null || true; look 'after the program ended'
fill /data/app.log 80M; tail -f /data/app.log >/dev/null 2>&1 & pid=$!
sleep 0.3; rm /data/app.log
for f in /proc/$pid/fd/*; do case $(readlink "$f") in /data/*) : > "$f";; esac; done
look 'emptied through /proc instead'; kill $pid; wait $pid 2>/dev/null || true

echo '== emptying the file instead'
fill /data/app.log 80M; tail -f /data/app.log >/dev/null 2>&1 & pid=$!; sleep 0.3
: > /data/app.log; look 'after : > app.log'; kill $pid; wait $pid 2>/dev/null || true

echo '== files below a mount point'
disk; mkdir /data/backup; fill /data/backup/old.tar 60M
mount -t tmpfs tmpfs /data/backup; look 'something is mounted on backup'
mkdir -p /look; mount --bind /data /look
echo "found through a second mount: $(du -sm /look/backup | cut -f1)M in backup"
umount /look /data/backup

echo '== no inodes left'
disk size=100m,nr_inodes=1000
i=0; while touch "/data/$i" 2>/tmp/err; do i=$((i + 1)); done
sed 's/.*: //' /tmp/err; look "after $i empty files"
df --output=itotal,iavail /data | tail -1 | awk '{ print "inodes: " $1 " in all, " $2 " free" }'

echo '== du and hard links, ls and holes'
disk; mkdir /data/mon /data/tue; fill /data/mon/a 30M; ln /data/mon/a /data/tue/a
echo "du mon tue:      $(du -sm /data/mon /data/tue | cut -f1 | tr '\n' ' ')"
echo "du tue:          $(du -sm /data/tue | cut -f1)"
truncate -s 1G /data/disk.img; echo "a 1 GB disk.img: ls $(($(stat -c %s /data/disk.img) / 1048576))M, du $(du -sm /data/disk.img | cut -f1)M"

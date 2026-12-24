#!/bin/sh
# What happens to log lines while logrotate runs. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -i --tmpfs /small:size=500m -v "$PWD/writer.py:/writer.py:ro" alpine:3.22 sh -eu <<'IN'
apk add -q logrotate python3
logrotate --version 2>&1 | head -1

# $1 name, $2 open mode of the writer, $3 options for logrotate
t() {
  rm -rf /log; mkdir /log; cd /log
  printf '/log/app.log {\n  rotate 5\n%s\n}\n' "$3" > /etc/demo.conf
  python3 /writer.py /log/app.log "$2" 2 > /tmp/n & pid=$!
  echo $pid > /tmp/pid
  sleep 1; logrotate -f -s /tmp/state /etc/demo.conf
  wait $pid
  written=$(cat /tmp/n)
  kept=$( { cat app.log* 2>/dev/null | tr -d '\000'; } | grep -c '^line [0-9]*$' || true)
  [ -e app.log.1.gz ] && kept=$((kept + $(zcat app.log.1.gz | grep -c '^line')))
  echo "== $1"
  echo "   lines lost: $((written - kept)) of $written"
  for f in app.log*; do echo "   $f: $(($(stat -c %s $f) / 1024)) KB, $(($(stat -c %b $f) / 2)) KB on disk"; done
}
t "rename only, the program is not told" a "  create"
t "rename and compress, the program is not told" a "  create
  compress"
t "copytruncate" a "  copytruncate"
t "copytruncate, file not opened for appending" w "  copytruncate"
t "rename, then SIGHUP" a "  create
  postrotate
    kill -HUP \$(cat /tmp/pid)
  endscript"
t "rename, SIGHUP, compress at once" a "  create
  compress
  postrotate
    kill -HUP \$(cat /tmp/pid)
  endscript"

echo "== is it rotated? (the limit is 50M)"
echo "                             small, 3 days old   60 MB, rotated today"
s() {
  r=""
  for c in "10 3" "61440 0"; do
    set -- "$1" $c
    rm -rf /log; mkdir /log; dd if=/dev/zero of=/log/app.log bs=1k count=$2 2>/dev/null
    printf '/log/app.log {\n  rotate 5\n%b\n}\n' "$1" > /etc/demo.conf
    d=$(date -d "@$(($(date +%s) - $3 * 86400))" +%Y-%-m-%-d)
    printf 'logrotate state -- version 2\n"/log/app.log" %s-0:0:0\n' "$d" > /tmp/state
    logrotate -s /tmp/state /etc/demo.conf
    [ -e /log/app.log.1 ] && r="$r yes" || r="$r no"
  done
  printf '   %-25s %-19s %s\n' "$(printf %b "$1" | tr '\n' ',' | sed 's/,/, /')" $r
}
s 'daily'
s 'daily\nsize 50M'
s 'size 50M\ndaily'
s 'daily\nmaxsize 50M'

echo "== deleting a 300 MB log file that is still open"
used() { df -k /small | awk 'NR==2 {print int($3 / 1024) " MB"}'; }
python3 -c "
import time
f = open('/small/big.log', 'wb'); f.write(b'x' * 300 * 2**20); f.flush(); time.sleep(4)" & pid=$!
sleep 2;   echo "   before:                 $(used) used"
rm /small/big.log
echo "   after rm:               $(used) used, ls shows $(ls /small | wc -l) files, /proc/PID/fd shows $(ls -l /proc/$pid/fd | grep -c '(deleted)') deleted file"
wait $pid; echo "   after the program ends: $(used) used"
IN

#!/usr/bin/env bash
# Encrypted backup, checks without the private key, and a restore drill.
set -euo pipefail
cd "$(dirname "$0")"

IMG=zlab-age-demo
VOLS="zlab-age-data zlab-age-nas zlab-age-keys zlab-age-pub"

cleanup() {
  # shellcheck disable=SC2086
  docker volume rm -f $VOLS >/dev/null 2>&1 || true
  docker image rm -f "$IMG" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

step() { printf '\n== %s\n' "$*"; }

step "build the image"
docker build -q -t "$IMG" . >/dev/null

# No container below has a network. Only what is mounted is available.
run() { docker run --rm --network none "$@"; }
keys()    { run -v zlab-age-keys:/keys -v zlab-age-pub:/pub "$IMG" bash -c "$1"; }
# The backup host sees the recipients file, never the key volume.
backup()  { run -v zlab-age-data:/data -v zlab-age-nas:/nas -v zlab-age-pub:/pub:ro "$IMG" \
              bash -c "cp /pub/recipients.txt /recipients.txt; $1"; }
restore() { run -v zlab-age-nas:/nas:ro -v zlab-age-keys:/keys:ro "$IMG" bash -c "$1"; }

step "two key pairs, a main one and a spare"
keys 'for k in main spare; do
        age-keygen -o /keys/$k.key 2>/dev/null
        age-keygen -y /keys/$k.key >> /pub/recipients.txt
      done; cut -c1-24 /pub/recipients.txt | sed "s/$/.../"'

step "sample data"
backup "sqlite3 /data/app.db \"create table orders(id integer primary key, note text);
  with recursive n(i) as (select 1 union all select i+1 from n where i<50000)
  insert into orders select i, hex(randomblob(40)) from n;\"; echo 'orders: 50000 rows'"

step "backup host: stream the dump through age"
backup '/app/backup.sh demo'

step "backup host: what can be checked without the key"
backup 'cd /nas && sha256sum -c demo.sha256
  age-inspect demo.sql.gz.age | sed -n "3,8p"
  age -d demo.sql.gz.age >/dev/null 2>&1 && echo "decrypted?!" || echo "cannot decrypt here, as intended"'

step "restore host: drill with the main key"
restore '/app/restore.sh demo /keys/main.key'

step "restore host: the same with the spare key"
restore '/app/restore.sh demo /keys/spare.key'

step "a dump that dies half-way is not published"
backup 'mv /data/app.db /data/app.db.ok; head -c 1500000 /data/app.db.ok > /data/app.db
  /app/backup.sh broken && echo "published?!" || echo "backup failed, as it should"
  ls /nas | grep broken || echo "nothing named broken on the NAS"
  mv /data/app.db.ok /data/app.db'

step "a damaged file: age reports it, but only after writing the good part"
restore 'cp /nas/demo.sql.gz.age /tmp/bad.age
  printf "\377\377\377" | dd of=/tmp/bad.age bs=1 seek=1500000 conv=notrunc 2>/dev/null
  if age -d -i /keys/main.key /tmp/bad.age > /tmp/out 2>/dev/null; then echo "accepted?!"; else
    echo "exit code not zero, $(stat -c %s /tmp/out) bytes already written"; fi'

step "done, removing everything"

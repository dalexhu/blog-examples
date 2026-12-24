#!/usr/bin/env bash
# Rolls a three-member MySQL group from one 8.4 patch release to another.
# Throwaway containers and made-up data. Everything is removed at the end.
set -uo pipefail
P=demo-gr; trap clean EXIT

q() { docker exec -i "$1" sh -c 'MYSQL_PWD=test exec mysql -h127.0.0.1 -uroot -N -B' 2>&1; }
up() { for _ in $(seq 100); do echo 'SELECT 1' | q "$1" 2>/dev/null | grep -qx 1 && return; sleep .5; done; echo "$1 does not start"; return 1; }
node() { # name id image
  docker run -d --name $1 --hostname $1 --network $P-net -v $1-data:/var/lib/mysql -e MYSQL_ROOT_PASSWORD=test $3 \
   --server-id=$2 --log-bin=b --gtid-mode=ON --enforce-gtid-consistency=ON --mysqlx=OFF --innodb-buffer-pool-size=128M --report-host=$1 \
   --plugin-load-add=group_replication.so --loose-group_replication_group_name=aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa \
   --loose-group_replication_local_address=$1:33061 --loose-group_replication_group_seeds=$P-1:33061,$P-2:33061,$P-3:33061 \
   --loose-group_replication_start_on_boot=OFF --loose-group_replication_recovery_get_public_key=ON --loose-group_replication_member_weight=$4 ${5:-} >/dev/null; }
acct() { echo "SET sql_log_bin=0; CREATE USER IF NOT EXISTS repl@'%' IDENTIFIED BY 'replpw'; GRANT REPLICATION SLAVE, BACKUP_ADMIN, CONNECTION_ADMIN, GROUP_REPLICATION_STREAM ON *.* TO repl@'%'; SET sql_log_bin=1;" | q $1; }
join() { echo "START GROUP_REPLICATION USER='repl', PASSWORD='replpw'" | q $1; for _ in $(seq 60); do [ "$(echo "SELECT member_state FROM performance_schema.replication_group_members WHERE member_id=@@server_uuid" | q $1)" = ONLINE ] && return; sleep .5; done; echo "$1 not ONLINE"; docker logs --tail 5 $1; }
members() { echo "SELECT member_host, member_state, member_role, member_version FROM performance_schema.replication_group_members ORDER BY 1" | q $1 | tr '\t' ' ' | paste -sd';' -; }
group() { # images...
  docker network create $P-net >/dev/null
  node $P-1 1 $1 90 "${2:-}"; node $P-2 2 $1 80 "${2:-}"; node $P-3 3 $1 70 "${2:-}"; for i in 1 2 3; do up $P-$i; done; sleep 3; for i in 1 2 3; do up $P-$i; acct $P-$i; echo 'RESET BINARY LOGS AND GTIDS' | q $P-$i; done
  echo "SET GLOBAL group_replication_bootstrap_group=ON; START GROUP_REPLICATION; SET GLOBAL group_replication_bootstrap_group=OFF" | q $P-1; join $P-2; join $P-3; }
clean() { docker rm -fv $(docker ps -aq --filter name=^$P-) >/dev/null 2>&1; docker volume rm $(docker volume ls -q --filter name=^$P-) >/dev/null 2>&1; docker network rm $P-net >/dev/null 2>&1; echo "left: $(docker ps -aq --filter name=^$P- | wc -l)"; }

say() { printf '\n== %s\n' "$*"; }
upgrade() { # number weight image
  docker stop -t 60 $P-$1 >/dev/null; docker rm $P-$1 >/dev/null; node $P-$1 $1 $3 $2; up $P-$1
  docker logs $P-$1 2>&1 | grep -oE "Server (up|down)grade from '[0-9]+' to '[0-9]+' completed"; join $P-$1; }
appoint() { echo "SELECT group_replication_set_as_primary('$(echo 'SELECT @@server_uuid' | q $P-$2)')" | q $P-$1; }
OLD=${OLD:-mysql:8.4.7} NEW=${NEW:-mysql:8.4.10}

say "a group on the old version"; group $OLD; members $P-1
echo "CREATE DATABASE app; CREATE TABLE app.t (id INT PRIMARY KEY AUTO_INCREMENT, v VARCHAR(40)); INSERT INTO app.t(v) VALUES ('a'),('b'),('c')" | q $P-1
say "upgrade member 3, and give it the highest weight"; upgrade 3 100 $NEW; members $P-1
say "try to make the upgraded member the primary: refused"; appoint 1 3
say "upgrade member 2"; upgrade 2 80 $NEW; members $P-1
say "the old primary leaves the group first, then is upgraded"
echo 'STOP GROUP_REPLICATION' | q $P-1; sleep 2; members $P-3; echo "INSERT INTO app.t(v) VALUES ('d')" | q $P-3; upgrade 1 90 $NEW; members $P-3
say "now that all versions match, a planned switch works"; appoint 3 1; members $P-1
say "one member can go back to the old version"; upgrade 2 80 $OLD; members $P-1
say "same data everywhere"; for i in 1 2 3; do echo "CHECKSUM TABLE app.t; SELECT COUNT(*) FROM app.t" | q $P-$i | paste -sd' ' -; done

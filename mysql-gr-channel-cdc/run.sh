#!/usr/bin/env bash
# Brings a MySQL 5.7 database without GTIDs into a group, and reads it from there with Debezium.
# Throwaway containers and made-up data. Everything is removed at the end.
set -uo pipefail
P=demo-cdc; trap clean EXIT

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
channel() { echo "SHOW REPLICA STATUS FOR CHANNEL 'legacy'\G" | docker exec -i $1 sh -c 'MYSQL_PWD=test mysql -h127.0.0.1 -uroot' | grep -E 'Replica_(IO|SQL)_Running:|Last_(IO|SQL)_Error: .|Exec_Source_Log_Pos' | cut -c1-200; }
connect() { # member file position
  echo "CHANGE REPLICATION SOURCE TO SOURCE_HOST='$P-old', SOURCE_USER='repl', SOURCE_PASSWORD='replpw', SOURCE_LOG_FILE='$2', SOURCE_LOG_POS=$3, ASSIGN_GTIDS_TO_ANONYMOUS_TRANSACTIONS=LOCAL FOR CHANNEL 'legacy'; CHANGE REPLICATION FILTER REPLICATE_IGNORE_TABLE=(app.log) FOR CHANNEL 'legacy'; START REPLICA FOR CHANNEL 'legacy'" | q $1; sleep 2; }
rows() { echo "SELECT GROUP_CONCAT(id, v ORDER BY id) FROM $2" | q $P-$1; }

say "MySQL 5.7 without GTIDs, a three-member 8.4 group, a downstream replica, a 9.7 target"
group mysql:8.4.10
docker run -d --name $P-old --network $P-net --platform linux/amd64 -e MYSQL_ROOT_PASSWORD=test mysql:5.7.44 --server-id=57 --log-bin=old-bin --binlog-format=ROW >/dev/null
docker run -d --name $P-r --network $P-net -e MYSQL_ROOT_PASSWORD=test mysql:8.4.10 --server-id=84 --log-bin=r --gtid-mode=ON --enforce-gtid-consistency=ON --mysqlx=OFF >/dev/null
docker run -d --name $P-t --network $P-net -e MYSQL_ROOT_PASSWORD=test mysql:9.7.2 --mysqlx=OFF >/dev/null
for n in old r t; do up $P-$n; done; sleep 5; for n in old r t; do up $P-$n; done
echo "CREATE USER repl@'%' IDENTIFIED WITH mysql_native_password BY 'replpw'; GRANT REPLICATION SLAVE ON *.* TO repl@'%'; RESET MASTER; CREATE DATABASE app; CREATE TABLE app.orders (id INT PRIMARY KEY AUTO_INCREMENT, v VARCHAR(40)); CREATE TABLE app.log (v INT); INSERT INTO app.orders(v) VALUES('a'),('b'),('c')" | q $P-old
connect $P-1 old-bin.000001 4; channel $P-1; echo "GTIDs assigned by the group member: $(echo 'SELECT @@gtid_executed' | q $P-1)"
# the image's first start leaves transactions of its own; a replica must not have any
echo "RESET BINARY LOGS AND GTIDS; CHANGE REPLICATION SOURCE TO SOURCE_HOST='$P-2', SOURCE_USER='repl', SOURCE_PASSWORD='replpw', SOURCE_AUTO_POSITION=1, GET_SOURCE_PUBLIC_KEY=1; START REPLICA" | q $P-r; sleep 2
echo "downstream replica: $(rows r app.orders)"

say "the primary cannot be switched while the channel runs"
echo "SELECT group_replication_set_as_primary('$(echo 'SELECT @@server_uuid' | q $P-2)')" | q $P-1
say "stop the channel, note the position, switch, create it again"
echo "STOP REPLICA FOR CHANNEL 'legacy'" | q $P-1
set -- $(echo "SELECT Master_log_name, Master_log_pos FROM mysql.slave_relay_log_info WHERE Channel_name='legacy'" | q $P-1); echo "position: $1 $2"
echo "RESET REPLICA ALL FOR CHANNEL 'legacy'; SELECT group_replication_set_as_primary('$(echo 'SELECT @@server_uuid' | q $P-2)')" | q $P-1
echo "INSERT INTO app.orders(v) VALUES('d')" | q $P-old; connect $P-2 $1 $2; channel $P-2; echo "source $(rows old app.orders) | member 3 $(rows 3 app.orders)"

say "Debezium reads the downstream replica and writes the target"
echo "CREATE DATABASE copy; CREATE TABLE copy.orders (id INT PRIMARY KEY, v VARCHAR(40)); CREATE USER sink@'%' IDENTIFIED BY 'sinkpw'; GRANT ALL ON copy.* TO sink@'%'" | q $P-t
echo "CREATE USER cdc@'%' IDENTIFIED BY 'cdcpw'; GRANT SELECT, SHOW DATABASES, REPLICATION SLAVE, REPLICATION CLIENT ON *.* TO cdc@'%'" | q $P-2; sleep 1
docker volume create $P-offsets >/dev/null; W=$(mktemp -d); cd "$W"
dbz() { docker rm -f $P-dbz >/dev/null 2>&1; cat > dbz.properties <<X
debezium.source.connector.class=io.debezium.connector.mysql.MySqlConnector
debezium.source.database.hostname=$1
debezium.source.database.port=3306
debezium.source.database.user=cdc
debezium.source.database.password=cdcpw
debezium.source.database.server.id=5401
debezium.source.topic.prefix=legacy
debezium.source.table.include.list=app[.]orders
debezium.source.snapshot.mode=initial
debezium.source.snapshot.locking.mode=none
debezium.source.offset.storage=org.apache.kafka.connect.storage.FileOffsetBackingStore
debezium.source.offset.storage.file.filename=/debezium/data/offsets.dat
debezium.source.offset.flush.interval.ms=500
debezium.source.schema.history.internal=io.debezium.storage.file.history.FileSchemaHistory
debezium.source.schema.history.internal.file.filename=/debezium/data/schema-history.dat
debezium.sink.type=jdbc
debezium.sink.jdbc.connection.url=jdbc:mysql://$P-t:3306/copy
debezium.sink.jdbc.connection.username=sink
debezium.sink.jdbc.connection.password=sinkpw
debezium.sink.jdbc.insert.mode=upsert
debezium.sink.jdbc.primary.key.mode=record_key
debezium.sink.jdbc.delete.enabled=true
debezium.sink.jdbc.schema.evolution=none
debezium.sink.jdbc.collection.name.format=orders
X
 docker create --name $P-dbz --network $P-net -v $P-offsets:/debezium/data -u 0 quay.io/debezium/server:3.7.1.Final >/dev/null; docker cp -q dbz.properties $P-dbz:/debezium/config/application.properties; docker start $P-dbz >/dev/null; }
want() { for _ in $(seq 70); do x=$(echo 'SELECT GROUP_CONCAT(id,v ORDER BY id) FROM copy.orders' | q $P-t); [ "$x" = "$1" ] && break; sleep .5; done; echo "target [$x] wanted [$1]"; }
dbz $P-r; want 1a,2b,3c,4d
say "stop it, change data, continue on member 3 with the same offsets"
docker stop -t 30 $P-dbz >/dev/null; echo "UPDATE app.orders SET v='B' WHERE id=2; DELETE FROM app.orders WHERE id=3; INSERT INTO app.orders(v) VALUES('e')" | q $P-old; dbz $P-3; want 1a,2B,4d,5e
say "a new column upstream stops the sink until the target has it"
echo "ALTER TABLE app.orders ADD memo VARCHAR(20); INSERT INTO app.orders(v,memo) VALUES('f','m')" | q $P-old; sleep 8
echo "running: $(docker inspect -f '{{.State.Running}}' $P-dbz)"; docker logs $P-dbz 2>&1 | grep -oE 'Cannot alter table[^"\\]*' | head -1
echo "ALTER TABLE copy.orders ADD memo VARCHAR(20)" | q $P-t; docker start $P-dbz >/dev/null; want 1a,2B,4d,5e,6f
rm -rf "$W"

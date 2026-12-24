#!/usr/bin/env bash
# Gets a table back from a delayed replica, as it was right before DROP TABLE.
# Two throwaway MySQL containers, made-up data. A 10 minute delay stands in for 24 hours.
set -euo pipefail
IMG=${IMG:-mysql:8.4}; DELAY=600; NET=demo-delayed; S=demo-delayed-source; R=demo-delayed-replica
clean() { docker rm -fv $S $R >/dev/null 2>&1 || true; docker network rm $NET >/dev/null 2>&1 || true; }
trap clean EXIT; clean; docker network create $NET >/dev/null
run() { local n=$1; shift; docker run -d --name "$n" --network $NET -e MYSQL_ROOT_PASSWORD=not-a-secret "$IMG" \
  --gtid-mode=ON --enforce-gtid-consistency=ON --mysqlx=OFF "$@" >/dev/null; }
q() { docker exec -i "$1" sh -c 'MYSQL_PWD=not-a-secret exec mysql -h127.0.0.1 -uroot -N -B'; }
up() { for _ in $(seq 90); do echo 'SELECT 1' | q "$1" >/dev/null 2>&1 && return; sleep 1; done; echo "$1 did not start" >&2; exit 1; }
rows() { echo "SELECT IF(COUNT(*), 'table exists', 'NO TABLE') FROM information_schema.tables WHERE table_schema='app' AND table_name='reading'" | q $R | tr '\n' ' '; echo "SELECT CONCAT(COUNT(*), ' rows') FROM app.reading" | q $R 2>/dev/null || echo; }
sql_thread() { docker exec -i $R sh -c 'MYSQL_PWD=not-a-secret mysql -h127.0.0.1 -uroot -E -e "SHOW REPLICA STATUS"' | sed -n 's/^ *Replica_SQL_Running: //p'; }

run $S --server-id=1 --log-bin=binlog; run $R --server-id=2 --skip-log-bin; up $S; up $R
q $S <<'Q'
CREATE USER repl@'%' IDENTIFIED BY 'not-a-secret'; GRANT REPLICATION SLAVE ON *.* TO repl@'%';
CREATE DATABASE app; CREATE TABLE app.reading (id INT PRIMARY KEY AUTO_INCREMENT, v VARCHAR(40));
INSERT INTO app.reading (v) SELECT UUID() FROM information_schema.columns LIMIT 2000;
Q
echo "CHANGE REPLICATION SOURCE TO SOURCE_HOST='$S', SOURCE_USER='repl', SOURCE_PASSWORD='not-a-secret', SOURCE_AUTO_POSITION=1, GET_SOURCE_PUBLIC_KEY=1; START REPLICA" | q $R
sleep 5; echo "STOP REPLICA SQL_THREAD; CHANGE REPLICATION SOURCE TO SOURCE_DELAY=$DELAY; START REPLICA SQL_THREAD" | q $R
echo "1. replica in sync, then delayed:        $(rows)"
echo "INSERT INTO app.reading (v) SELECT UUID() FROM information_schema.columns LIMIT 500" | q $S
echo 'DROP TABLE app.reading' | q $S
bad=$(echo "SELECT CONCAT(@@server_uuid, ':', REGEXP_REPLACE(@@GLOBAL.gtid_executed, '^.*[-:]', ''))" | q $S)
sleep 2; echo "2. dropped on the source, replica has:   $(rows)"
echo 'STOP REPLICA SQL_THREAD' | q $R
echo "START REPLICA SQL_THREAD UNTIL SQL_BEFORE_GTIDS='$bad'" | q $R; sleep 10
echo "3. UNTIL alone, after 10 s:              $(rows)"
echo "STOP REPLICA SQL_THREAD; CHANGE REPLICATION SOURCE TO SOURCE_DELAY=0; START REPLICA SQL_THREAD UNTIL SQL_BEFORE_GTIDS='$bad'" | q $R
for _ in $(seq 60); do [ "$(sql_thread)" = No ] && break; sleep 1; done
echo "4. with the delay at 0:                  $(rows)"
echo "CHANGE REPLICATION SOURCE TO SOURCE_DELAY=$DELAY" | q $R
docker exec $R sh -c 'MYSQL_PWD=not-a-secret mysqldump -h127.0.0.1 -uroot --single-transaction --set-gtid-purged=OFF app reading' |
  docker exec -i $S sh -c 'MYSQL_PWD=not-a-secret mysql -h127.0.0.1 -uroot -e "CREATE DATABASE rescue" && MYSQL_PWD=not-a-secret mysql -h127.0.0.1 -uroot rescue'
echo "5. copied back beside the live database: $(echo 'SELECT COUNT(*) FROM rescue.reading' | q $S) rows"
docker restart $R >/dev/null; up $R; sleep 5; echo "6. restart with the delay restored:      $(rows)"
echo "STOP REPLICA SQL_THREAD; CHANGE REPLICATION SOURCE TO SOURCE_DELAY=0" | q $R
docker restart $R >/dev/null; up $R; sleep 5; echo "7. restart with the delay left at 0:     $(rows)"

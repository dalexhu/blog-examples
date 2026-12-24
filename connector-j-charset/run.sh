#!/usr/bin/env bash
# The same characters written with an old and a new MySQL driver. Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
net=zlab-charset-$$
cleanup() { docker rm -fv $net-db >/dev/null 2>&1 || true; docker network rm $net >/dev/null 2>&1 || true; }
trap cleanup EXIT
docker network create $net >/dev/null
# A legacy server: everything defaults to latin1.
docker run -d --name $net-db --network $net --network-alias db -e MYSQL_ROOT_PASSWORD=demo-only -e MYSQL_DATABASE=demo mysql:8.4 \
  --character-set-server=latin1 --collation-server=latin1_swedish_ci --mysql-native-password=ON >/dev/null
for i in $(seq 60); do docker logs $net-db 2>&1 | grep -q 'port: 3306' && break; sleep 1; done
docker exec -i $net-db mysql -uroot -pdemo-only demo 2>/dev/null <<'SQL'
create user demo identified with mysql_native_password by 'demo-only';
grant all on demo.* to demo;
create table old_table (v varchar(20)) charset latin1;
create table new_table (v varchar(20)) charset utf8mb4;
SQL
docker run --rm -i --network $net -v "$PWD/Charset.java:/src/Charset.java:ro" eclipse-temurin:21-jdk bash -eu <<'IN'
cd /tmp; m=https://repo1.maven.org/maven2
curl -sfo old.jar $m/mysql/mysql-connector-java/5.1.49/mysql-connector-java-5.1.49.jar
curl -sfo new.jar $m/com/mysql/mysql-connector-j/8.4.0/mysql-connector-j-8.4.0.jar
javac -encoding UTF-8 -d . /src/Charset.java
t() { echo "== $1"; java -cp $2:. Charset "$3" $4 2>/dev/null; }
t "driver 5.1.49, latin1 table" old.jar "" old_table
t "driver 8.4.0, latin1 table" new.jar "" old_table
t "driver 8.4.0, latin1 table, characterEncoding=Cp1252" new.jar "&characterEncoding=Cp1252" old_table
t "driver 8.4.0, latin1 table, characterEncoding=latin1" new.jar "&characterEncoding=latin1" old_table
t "driver 8.4.0, utf8mb4 table" new.jar "" new_table
IN

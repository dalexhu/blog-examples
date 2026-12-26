#!/bin/sh
# Spring events with a database table behind them. Needs only Docker.
set -eu
cd "$(dirname "$0")"
MYSQL="${MYSQL:-mysql:8.4}"
MAVEN="${MAVEN:-maven:3.9-eclipse-temurin-21}"

cleanup() {
  docker rm -fv zlab-evt-app zlab-evt-db >/dev/null 2>&1 || true
  docker volume rm zlab-evt-m2 >/dev/null 2>&1 || true
  docker network rm zlab-evt-net >/dev/null 2>&1 || true
}
trap cleanup EXIT
trap 'exit 1' INT TERM
cleanup

docker network create zlab-evt-net >/dev/null
docker run -d --name zlab-evt-db --network zlab-evt-net -e MYSQL_ROOT_PASSWORD=demo-only "$MYSQL" >/dev/null
docker run -d --name zlab-evt-app --network zlab-evt-net -v "$PWD:/src:ro" -v zlab-evt-m2:/root/.m2 \
  "$MAVEN" sleep infinity >/dev/null

echo "building (the first run downloads the libraries)"
docker exec zlab-evt-app sh -c 'cp -r /src /w && cd /w && mvn -q -B package > /tmp/log 2>&1 || { tail -40 /tmp/log; exit 1; }'

# By name, over TCP: the first start of the image listens only on its socket
i=0
until docker exec zlab-evt-db mysql -h zlab-evt-db -uroot -pdemo-only -e 'SELECT 1' >/dev/null 2>&1; do
  i=$((i + 1)); [ "$i" -lt 60 ] || { echo "MySQL did not start"; exit 1; }
  sleep 1
done

sql()   { docker exec zlab-evt-db mysql -uroot -pdemo-only -N demo -e "$1" 2>/dev/null; }
table() { docker exec zlab-evt-db mysql -uroot -pdemo-only -t demo -e "$1" 2>/dev/null | sed 's/^/   /'; }
fresh() { docker exec zlab-evt-db mysql -uroot -pdemo-only -e 'DROP DATABASE IF EXISTS demo; CREATE DATABASE demo' 2>/dev/null
          docker exec -i zlab-evt-db mysql -uroot -pdemo-only demo < src/main/resources/schema.sql 2>/dev/null; }
app()   { node="$1"; shift; docker exec -e NODE="$node" zlab-evt-app java -XX:TieredStopAtLevel=1 -jar /w/target/app.jar "$@"; }
runs()  { table "SELECT r.event_id, IFNULL(e.parent_id, '') parent, e.type, r.handler, r.status, r.attempts, IFNULL(r.last_error, '') last_error
                 FROM event_run r JOIN event e ON e.id = r.event_id ORDER BY 1, 4"; }

echo; echo "1. The order is rolled back"
fresh; app a plain-rollback-inside
echo "   @EventListener:              orders $(sql 'SELECT COUNT(*) FROM orders'), mails $(sql 'SELECT COUNT(*) FROM mail')"
fresh; app a plain-rollback-after-commit
echo "   @TransactionalEventListener: orders $(sql 'SELECT COUNT(*) FROM orders'), mails $(sql 'SELECT COUNT(*) FROM mail')"

echo; echo "2. The process dies right after the commit, then starts again"
fresh; app a plain-crash || true
app a wait
echo "   @TransactionalEventListener: orders $(sql 'SELECT COUNT(*) FROM orders'), mails $(sql 'SELECT COUNT(*) FROM mail')"
fresh; app a table-crash || true
echo "   with the table, before:      orders $(sql 'SELECT COUNT(*) FROM orders'), mails $(sql 'SELECT COUNT(*) FROM mail'), waiting runs $(sql "SELECT COUNT(*) FROM event_run WHERE status = 'PENDING'")"
app a work --events.sweep=true
echo "   with the table, after:       orders $(sql 'SELECT COUNT(*) FROM orders'), mails $(sql 'SELECT COUNT(*) FROM mail'), waiting runs $(sql "SELECT COUNT(*) FROM event_run WHERE status = 'PENDING'")"

echo; echo "3. The mail server is down: three attempts, then it waits for a person"
fresh; app a place 1 --events.sweep=true --demo.mail=down
runs
echo "   the mail server is back, retry that one run"
sql "UPDATE event_run SET status = 'PENDING', attempts = 0, due_at = NOW(3) WHERE status = 'DEAD'"
app a work --events.sweep=true
runs
table "SELECT handler, COUNT(*) AS times_started FROM started GROUP BY handler ORDER BY 1"

echo; echo "4. Node a dies inside a handler, before the commit"
fresh; app a place 1 --demo.stock=crash || true
echo "   left behind: $(sql "SELECT CONCAT(handler, ' ', status, ' by ', node) FROM event_run WHERE handler = 'reserve-stock'")"
sleep 2
app b work --events.sweep=true
echo "   reserve-stock started $(sql "SELECT COUNT(*) FROM started WHERE handler = 'reserve-stock'") times, stock went down by $(sql 'SELECT 1000 - quantity FROM stock')"

fresh; app a place 1 --demo.mail=crash || true
sleep 2
app b work --events.sweep=true
echo "   the same right after sending the mail: mails $(sql 'SELECT COUNT(*) FROM mail')"

echo; echo "5. Node a is only slow, and node b takes over its claim"
fresh; app a place 1 --demo.stock=slow --logging.pattern.console='   log: %m%n' & a=$!
sleep 3; app b work --events.sweep=true; wait $a
echo "   reserve-stock started $(sql "SELECT COUNT(*) FROM started WHERE handler = 'reserve-stock'") times, stock went down by $(sql 'SELECT 1000 - quantity FROM stock')"

echo; echo "6. Two nodes, 200 orders, 600 runs"
count() {
  echo "   $1: started $(sql 'SELECT COUNT(*) FROM started') times," \
       "more than once $(sql 'SELECT COUNT(*) FROM (SELECT 1 FROM started GROUP BY event_id, handler HAVING COUNT(*) > 1) x')," \
       "by a $(sql "SELECT COUNT(*) FROM started WHERE node = 'a'"), by b $(sql "SELECT COUNT(*) FROM started WHERE node = 'b'")"
}
both() { for p in "$@"; do wait "$p" || { echo "one of the two nodes failed"; exit 1; }; done; }
fresh; app a store-only 200
app a work --events.sweep=true --demo.no-lock=true --logging.level.example=OFF & a=$!
app b work --events.sweep=true --demo.no-lock=true --logging.level.example=OFF & b=$!; both $a $b
count "plain SELECT          "
fresh; app a store-only 200
app a work --events.sweep=true & a=$!; app b work --events.sweep=true & b=$!; both $a $b
count "FOR UPDATE SKIP LOCKED"

echo; echo "7. Clean up what is done (here: at once, normally after some weeks)"
sql "UPDATE event_run SET status = 'DEAD', due_at = NULL WHERE event_id = 1 AND handler = 'reserve-stock'"
sql "DELETE FROM event WHERE created_at < NOW(3) AND NOT EXISTS
     (SELECT 1 FROM event_run r WHERE r.event_id = event.id AND r.status <> 'DONE') LIMIT 1000"
echo "   events left: $(sql 'SELECT COUNT(*) FROM event') (the one with a run that is not DONE)"

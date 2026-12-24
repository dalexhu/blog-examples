#!/bin/sh
# ./run.sh        start everything, run the demo, remove everything
# ./run.sh keep   the same, but leave it running: http://127.0.0.1:9123/ (dev / fake-dev, dba / fake-dba)
set -eu
cd "$(dirname "$0")"
down() { docker compose down -v --remove-orphans >/dev/null 2>&1; }
[ "${1:-}" = keep ] || trap down EXIT
down || true
docker compose up -d --quiet-pull

in_archery() { docker compose exec -T archery bash -c "cd /opt/archery && . /opt/venv4archery/bin/activate && $1"; }

echo "waiting for the web server ..."
in_archery 'for i in $(seq 60); do (: < /dev/tcp/127.0.0.1/8888) 2>/dev/null && exit 0; sleep 1; done; exit 1'
echo "creating Archery's tables ..."
in_archery '(python3 manage.py makemigrations sql && python3 manage.py migrate &&
  python3 manage.py dbshell < sql/fixtures/auth_group.sql) >/tmp/init.log 2>&1 || { tail -20 /tmp/init.log; exit 1; }'
in_archery 'python3 /example/setup.py 2>/dev/null' | tail -1
in_archery 'python3 /example/demo.py'

echo
echo "== 9. What the database saw: who changed or read the customer table"
docker compose exec -T mysql mysql -uroot -pfake-root -t -e "
  SELECT user_host, COUNT(*) statements FROM mysql.general_log
  WHERE command_type = 'Query' AND CONVERT(argument USING utf8mb4) REGEXP '^(select|update|insert|delete|alter).*customer'
    AND user_host LIKE 'archery_shop%' GROUP BY user_host" 2>/dev/null

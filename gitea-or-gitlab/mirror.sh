#!/usr/bin/env bash
# Two Gitea servers: "source" plays the main Git server, "mirror" pulls from it and is read-only.
# Shows what a pull mirror copies, what it leaves out, and what still works when the source is gone.
set -euo pipefail

IMAGE=${IMAGE:-gitea/gitea:28.5.0-rootless}
NET=zlab-git-net SRC=zlab-git-source MIR=zlab-git-mirror
AUTH=demo:not-a-real-password

cleanup() {
  docker rm -f "$SRC" "$MIR" >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

start() {   # name, then extra settings
  local name=$1; shift
  docker run -d --name "$name" --network "$NET" --tmpfs /var/lib/gitea:uid=1000,gid=1000 --tmpfs /etc/gitea:uid=1000,gid=1000 \
    -e GITEA__database__DB_TYPE=sqlite3 -e GITEA__security__INSTALL_LOCK=true \
    -e GITEA__service__DISABLE_REGISTRATION=true "$@" "$IMAGE" >/dev/null
  for _ in $(seq 60); do
    docker exec "$name" curl -sf -o /dev/null http://localhost:3000/api/healthz && break
    sleep 1
  done
  docker exec "$name" gitea admin user create --admin --username demo --password "${AUTH#*:}" \
    --email demo@example.com --must-change-password=false >/dev/null
}
api() {     # server method path [json]
  docker exec "$1" curl -sf -u "$AUTH" -X "$2" -H 'Content-Type: application/json' \
    ${4:+-d "$4"} "http://localhost:3000/api/v1$3"
}
tip()    { docker exec "$1" git ls-remote "http://$AUTH@localhost:3000/demo/app.git" refs/heads/main | cut -c1-10; }
issues() { api "$1" GET '/repos/demo/app/issues?state=all' 2>/dev/null | grep -o '"number":' | wc -l | tr -d ' ' || true; }

docker network create "$NET" >/dev/null
start "$SRC"
start "$MIR" -e GITEA__mirror__DISABLE_NEW_PUSH=true -e GITEA__repository__MAX_CREATION_LIMIT=0 \
  -e GITEA__migrations__ALLOW_LOCALNETWORKS=true

api "$SRC" POST /user/repos '{"name":"app","auto_init":true,"default_branch":"main"}' >/dev/null
api "$SRC" POST /repos/demo/app/tags '{"tag_name":"v1","target":"main"}' >/dev/null
api "$SRC" POST /repos/demo/app/issues '{"title":"an issue"}' >/dev/null

api "$MIR" POST /repos/migrate "{\"clone_addr\":\"http://$SRC:3000/demo/app.git\",\"repo_name\":\"app\",\"mirror\":true,
  \"private\":true,\"auth_username\":\"demo\",\"auth_password\":\"${AUTH#*:}\",\"mirror_interval\":\"1h\"}" >/dev/null
echo "1. mirrored      source $(tip "$SRC")  mirror $(tip "$MIR")"
echo "2. issues        source $(issues "$SRC")           mirror $(issues "$MIR")"

# one new commit on the source: the mirror is behind until its next sync
api "$SRC" POST /repos/demo/app/contents/new.txt '{"content":"aGVsbG8K","message":"second commit"}' >/dev/null
echo "3. new commit    source $(tip "$SRC")  mirror $(tip "$MIR")   <- behind"
api "$MIR" POST /repos/demo/app/mirror-sync >/dev/null
for _ in $(seq 30); do [ "$(tip "$SRC")" = "$(tip "$MIR")" ] && break; sleep 1; done
echo "4. after a sync  source $(tip "$SRC")  mirror $(tip "$MIR")"

# the mirror takes no pushes, and still serves clones when the source is down
docker exec "$MIR" sh -c "cd /tmp && git clone -q http://$AUTH@localhost:3000/demo/app.git w && cd w &&
  git -c user.name=demo -c user.email=demo@example.com commit -q --allow-empty -m x"
if docker exec "$MIR" git -C /tmp/w push -q origin main 2>/tmp/zlab-git-push.txt; then echo "5. push          accepted?!"; exit 1
else echo "5. push refused  $(grep -m1 -iE 'mirror|denied|forbidden|403' /tmp/zlab-git-push.txt || tail -1 /tmp/zlab-git-push.txt)"; fi
rm -f /tmp/zlab-git-push.txt
docker stop -t 5 "$SRC" >/dev/null
docker exec "$MIR" git clone -q "http://$AUTH@localhost:3000/demo/app.git" /tmp/again
echo "6. source stopped, clone from the mirror has $(docker exec "$MIR" git -C /tmp/again rev-list --count HEAD) commits and tag $(docker exec "$MIR" git -C /tmp/again tag)"

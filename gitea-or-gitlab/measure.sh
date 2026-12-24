#!/usr/bin/env bash
# Start time and idle memory of a fresh, empty Git server in Docker.
#   ./measure.sh gitea        about 2 minutes
#   ./measure.sh gitlab       about 15 minutes, 3.5 GB image, 8 GB of memory for Docker
# IDLE (seconds to wait before reading memory), CPUS and MEMORY can be set in the environment.
set -euo pipefail

CPUS=${CPUS:-0-3}
MEMORY=${MEMORY:-8g}
PORT=${PORT:-13080}

case "${1:-}" in
  gitea)
    IMAGE=${IMAGE:-gitea/gitea:28.5.0-rootless}; PAGE=/user/login; INSIDE=3000; IDLE=${IDLE:-60}
    OPTS=(-v zlab-git-m-data:/var/lib/gitea -v zlab-git-m-conf:/etc/gitea
          -e GITEA__database__DB_TYPE=sqlite3 -e GITEA__security__INSTALL_LOCK=true) ;;
  gitlab)
    IMAGE=${IMAGE:-gitlab/gitlab-ce:19.7.0-ce.0}; PAGE=/users/sign_in; INSIDE=80; IDLE=${IDLE:-300}
    OPTS=(-v zlab-git-m-data:/var/opt/gitlab -v zlab-git-m-conf:/etc/gitlab --shm-size 256m) ;;
  *) echo "usage: $0 gitea|gitlab" >&2; exit 2 ;;
esac

NAME=zlab-git-m
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  docker volume rm zlab-git-m-data zlab-git-m-conf >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup

now() { perl -MTime::HiRes=time -e 'printf "%.2f", time'; }
wait_page() {   # seconds from $1 until the sign-in page answers 200
  local code
  while :; do
    code=$(curl -s -o /dev/null -m 5 -w '%{http_code}' "http://127.0.0.1:$PORT$PAGE" || true)
    [ "$code" = 200 ] && break
    [ "$(docker inspect -f '{{.State.Running}}' "$NAME")" = true ] || { docker logs --tail 20 "$NAME"; exit 1; }
    sleep 0.2
  done
  perl -e 'printf "%.1f s\n", $ARGV[0]-$ARGV[1]' "$(now)" "$1"
}
memory() { docker stats --no-stream --format '{{.MemUsage}}' "$NAME"; }

docker image inspect "$IMAGE" >/dev/null 2>&1 || docker pull -q "$IMAGE"
echo "image:          $IMAGE, $(docker image inspect -f '{{.Architecture}}' "$IMAGE"), $(docker image inspect -f '{{.Size}}' "$IMAGE" | awk '{printf "%.0f MB", $1/1e6}') unpacked"
echo "docker:         $(docker info -f '{{.Architecture}}'), container limited to CPUs $CPUS and $MEMORY"

t=$(now)
docker run -d --name "$NAME" --cpuset-cpus "$CPUS" --memory "$MEMORY" -p "127.0.0.1:$PORT:$INSIDE" "${OPTS[@]}" "$IMAGE" >/dev/null
echo "first start:    $(wait_page "$t")"
sleep "$IDLE"; echo "idle memory:    $(memory) after $IDLE s"
for i in 1 2 3; do
  docker stop -t 120 "$NAME" >/dev/null
  t=$(now); docker start "$NAME" >/dev/null
  echo "restart $i:      $(wait_page "$t")"
done
sleep "$IDLE"; echo "idle memory:    $(memory) after $IDLE s"

#!/usr/bin/env bash
# Jenkins built from files only: jobs run from Git, a pipeline change is linted and tried on a branch,
# and the whole server is thrown away and recreated. Everything is removed at the end; KEEP=1 leaves it running.
set -uo pipefail
cd "$(dirname "$0")"

PORT=${PORT:-18090}
IMAGE=zlab-jenkins-demo CTRL=zlab-jenkins-controller WORKER=zlab-jenkins-worker NET=zlab-jenkins-net
PASS=demo-admin-not-a-real-password
TOKEN=demo-token-not-a-real-secret
URL=http://127.0.0.1:$PORT
WORK=$(mktemp -d)
fail=0

remove() { docker rm -fv $CTRL $WORKER >/dev/null 2>&1; docker network rm $NET >/dev/null 2>&1; }
cleanup() {
  rm -rf "$WORK"
  if [ -n "${KEEP:-}" ]; then echo "Left running: $URL (admin / $PASS). Remove with: docker rm -fv $CTRL $WORKER; docker network rm $NET"
  else remove; fi
}
trap cleanup EXIT
remove

ok()   { echo "PASS  $1"; }
bad()  { echo "FAIL  $1"; fail=1; }
check() { if [ "$2" = "$3" ]; then ok "$1: $2"; else bad "$1: got '$2', expected '$3'"; fi; }
die()  { echo "FAIL  $1"; docker logs $CTRL 2>&1 | tail -30; exit 1; }

# ---- Jenkins over HTTP. A password sign-in needs a crumb and the session it belongs to.
jget()  { curl -gsS -u "admin:$PASS" "$URL$1"; }
jpost() { # jpost <path> <curl arguments...>
  local path=$1; shift
  curl -gsS -u "admin:$PASS" -b "$WORK/cookies" -H "$CRUMB" -X POST "$@" "$URL$path"
}
login() { CRUMB=$(curl -fsS -u "admin:$PASS" -c "$WORK/cookies" "$URL/crumbIssuer/api/json" |
            sed -n 's/.*"crumb":"\([^"]*\)".*/Jenkins-Crumb: \1/p'); }
jobs()  { jget '/api/json?tree=jobs[name]' | grep -o '"name":"[^"]*"' | cut -d'"' -f4 | sort | xargs; }
last()  { jget "/job/$1/api/json?tree=lastBuild[number]" | sed -n 's/.*"number":\([0-9]*\).*/\1/p' | grep . || echo 0; }
wait_build() { # wait_build <job> <number>, prints the result
  local r
  for _ in $(seq 60); do
    r=$(jget "/job/$1/$2/api/json?tree=result" 2>/dev/null | sed -n 's/.*"result":"\([A-Z]*\)".*/\1/p')
    [ -n "$r" ] && { echo "$r"; return; }
    sleep 1
  done
  echo TIMEOUT
}
start()   { jpost "/job/$1/$2" -o /dev/null -w '%{http_code}'; }     # $2: build or buildWithParameters
results() { jget "/job/$1/$2/consoleText" | grep '^RESULT' | sed 's/^RESULT /      /'; }
lint()    { jpost /pipeline-model-converter/validate --form "jenkinsfile=<$1"; }

start_controller() {
  docker run -d --name $CTRL --network $NET -p "127.0.0.1:$PORT:8080" --memory 1536m \
    -v "$PWD/casc:/casc:ro" -e CASC_JENKINS_CONFIG=/casc/jenkins.yaml \
    -e DEMO_URL="$URL/" -e DEMO_ADMIN_PASSWORD="$PASS" -e DEMO_DEPLOY_TOKEN="$TOKEN" \
    -e JAVA_OPTS="-Xmx768m -Djenkins.install.runSetupWizard=false -Dhudson.plugins.git.GitStatus.NOTIFY_COMMIT_ACCESS_CONTROL=disabled-for-polling" \
    $IMAGE >/dev/null || die "the controller did not start"
  for _ in $(seq 90); do curl -fsS -o /dev/null -u "admin:$PASS" "$URL/api/json" 2>/dev/null && break; sleep 1; done
  login; [ -n "$CRUMB" ] || die "Jenkins did not answer"
  local secret
  secret=$(jget /computer/worker/jenkins-agent.jnlp | sed -n 's/.*<application-desc[^>]*><argument>\([^<]*\)<.*/\1/p')
  docker exec -d $WORKER sh -c "curl -fsS http://$CTRL:8080/jnlpJars/agent.jar -o /tmp/agent.jar &&
    exec java -Xmx128m -jar /tmp/agent.jar -url http://$CTRL:8080/ -name worker -secret $secret -webSocket -workDir /tmp/agent"
  for _ in $(seq 60); do jget '/computer/worker/api/json?tree=offline' | grep -q '"offline":false' && return; sleep 1; done
  die "the build agent did not connect"
}

# ---- Git, inside the worker container
push() { # push <repository> <branch> <message>, reads "file" from the host path in $4
  docker cp -q "$4" "$WORKER:/tmp/incoming" && docker exec $WORKER sh -ec "
    cd /tmp/work/$1 && git checkout -q $2 2>/dev/null || git checkout -q -b $2
    cat /tmp/incoming > '$5' && git add -A && git commit -qm '$3' && git push -q origin $2 2>&1 | sed 's/^remote: /      git: /'"
}

echo "== Build the image (pinned Jenkins, pinned plugins)"
docker build -q -t $IMAGE . >/dev/null || exit 1
docker network create $NET >/dev/null || exit 1

# The worker plays two parts to keep the example at two containers: Git server and build agent.
docker run -d --name $WORKER --network $NET --memory 768m --entrypoint sh $IMAGE -ec "
  git config --global user.name demo; git config --global user.email demo@example.com; git config --global init.defaultBranch main
  mkdir -p /tmp/git /tmp/work
  for r in app pipelines; do
    git init -q --bare /tmp/git/\$r.git; git clone -q /tmp/git/\$r.git /tmp/work/\$r 2>/dev/null
    # The webhook: tell Jenkins which repository changed, nothing else.
    printf '#!/bin/sh\ncurl -s -m 5 \"http://$CTRL:8080/git/notifyCommit?url=git://$WORKER/%s.git\" | head -1 || true\n' \$r > /tmp/git/\$r.git/hooks/post-receive
    chmod +x /tmp/git/\$r.git/hooks/post-receive
  done
  exec git daemon --reuseaddr --export-all --base-path=/tmp/git /tmp/git" >/dev/null || exit 1
for _ in $(seq 20); do docker exec $WORKER test -x /tmp/git/pipelines.git/hooks/post-receive && break; sleep 0.5; done

echo app-1 > "$WORK/v"
push app main "app 1" "$WORK/v" version.txt
push app dev "app 1" "$WORK/v" version-dev.txt
push pipelines main "first pipeline" pipeline/Jenkinsfile Jenkinsfile

echo; echo "== 1. Start Jenkins. Nobody opens the web page"
t=$SECONDS; start_controller; echo "      ready after $((SECONDS - t)) s"
FIRST_JOBS=$(jobs)
check "jobs" "$FIRST_JOBS" "deploy-dev deploy-dev-try deploy-prod"

echo; echo "== 2. A push before the job has ever run is lost; after the first run it is not"
echo app-2 > "$WORK/v"; push app dev "app 2" "$WORK/v" version.txt
sleep 6
check "runs of deploy-dev after the push" "$(last deploy-dev)" 0
start deploy-dev build >/dev/null
check "deploy-dev #1, started by hand" "$(wait_build deploy-dev 1)" SUCCESS
results deploy-dev 1
start deploy-prod build >/dev/null
check "deploy-prod #1, started by hand" "$(wait_build deploy-prod 1)" SUCCESS
echo app-3 > "$WORK/v"; push app dev "app 3" "$WORK/v" version.txt
check "deploy-dev #2, started by the push" "$(wait_build deploy-dev 2)" SUCCESS
results deploy-dev 2 | head -1
echo app-3 > "$WORK/v"; push app main "app 3" "$WORK/v" version.txt
sleep 6
check "a push to the production branch starts nothing; last run" "$(last deploy-prod)" 1

echo; echo "== 3. A broken pipeline is caught before it is merged"
sed 's/steps {/step {/' pipeline/Jenkinsfile > "$WORK/broken"
out=$(lint "$WORK/broken")
grep -q "Errors encountered" <<<"$out" && ok "the linter refuses it" || bad "the linter accepted it: $out"
grep -m2 'WorkflowScript' <<<"$out" | sed 's/^/      /'
sed "s/credentialsId: 'demo-deploy-token'/credentialsId: 'no-such-id'/" pipeline/Jenkinsfile > "$WORK/wrong"
grep -q "successfully validated" <<<"$(lint "$WORK/wrong")" && ok "it does accept a credential id that does not exist" || bad "unexpected linter answer"
push pipelines try "wrong credential id" "$WORK/wrong" Jenkinsfile
start deploy-dev-try build >/dev/null
check "the try job finds that one: deploy-dev-try #1" "$(wait_build deploy-dev-try 1)" FAILURE
jget /job/deploy-dev-try/1/consoleText | grep -m1 'no-such-id' | sed 's/^/      /'

echo; echo "== 4. Change the pipeline: v1 becomes v2, and the default tag becomes tag-2"
sed -e 's/pipeline=v1/pipeline=v2/' -e "s/defaultValue: 'tag-1'/defaultValue: 'tag-2'/" pipeline/Jenkinsfile > "$WORK/v2"
grep -q "successfully validated" <<<"$(lint "$WORK/v2")" && ok "linted" || bad "lint"
push pipelines try "pipeline v2" "$WORK/v2" Jenkinsfile
start deploy-dev-try buildWithParameters >/dev/null
check "tried on the branch: deploy-dev-try #2" "$(wait_build deploy-dev-try 2)" SUCCESS
results deploy-dev-try 2 | head -1
before=$(last deploy-dev)
push pipelines main "pipeline v2" "$WORK/v2" Jenkinsfile
sleep 6
check "merging the pipeline starts no run; last run" "$(last deploy-dev)" "$before"
for n in 3 4; do
  start deploy-dev buildWithParameters >/dev/null
  check "deploy-dev #$n" "$(wait_build deploy-dev $n)" SUCCESS
  results deploy-dev $n | head -1
done
grep -q 'pipeline=v2 tag=tag-1' <<<"$(results deploy-dev 3)" && ok "new pipeline, but still the OLD default on its first run" || bad "run 3 differs"
grep -q 'pipeline=v2 tag=tag-2' <<<"$(results deploy-dev 4)" && ok "the new default arrives one run later" || bad "run 4 differs"

echo; echo "== 5. Two different jobs deploy to the same target at once"
start deploy-dev buildWithParameters >/dev/null; start deploy-dev-try buildWithParameters >/dev/null
a=$(wait_build deploy-dev 5); b=$(wait_build deploy-dev-try 3)
check "both finish" "$a $b" "SUCCESS SUCCESS"
waited=$( { jget /job/deploy-dev/5/consoleText; jget /job/deploy-dev-try/3/consoleText; } | grep -iE 'locked by|is locked|waiting for' | head -1)
[ -n "$waited" ] && ok "one waited for the lock" || bad "nobody waited"
echo "      $waited"

echo; echo "== 6. Throw the whole Jenkins away and start a new one from the same files"
docker rm -fv $CTRL >/dev/null; sleep 1
t=$SECONDS; start_controller; echo "      ready after $((SECONDS - t)) s"
check "jobs" "$(jobs)" "$FIRST_JOBS"
check "build history (not in Git, so gone); last run" "$(last deploy-dev)" 0
start deploy-dev build >/dev/null
check "deploy-dev #1 on the new server" "$(wait_build deploy-dev 1)" SUCCESS
results deploy-dev 1 | head -2

echo; [ $fail = 0 ] && echo "All checks passed" || echo "Some checks FAILED"
exit $fail

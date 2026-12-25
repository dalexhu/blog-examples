#!/usr/bin/env bash
# Try S3 Object Lock against a local S3-compatible server. No AWS account is used.
set -uo pipefail
cd "$(dirname "$0")"

SERVER=zlab-worm-s3 CLI=zlab-worm-cli NET=zlab-worm-net
SERVER_IMAGE=${SERVER_IMAGE:-chrislusf/seaweedfs:4.59}
CLI_IMAGE=${CLI_IMAGE:-amazon/aws-cli:2.44.8}
B=zlab-worm
fail=0

cleanup() { docker rm -fv $SERVER $CLI >/dev/null 2>&1; docker network rm $NET >/dev/null 2>&1; }
trap cleanup EXIT
cleanup

docker network create $NET >/dev/null || exit 1
docker run -d --name $SERVER --network $NET -v "$PWD/s3.json:/etc/s3.json:ro" "$SERVER_IMAGE" \
  server -dir=/data -s3 -s3.config=/etc/s3.json >/dev/null || exit 1
docker run -d --name $CLI --network $NET --entrypoint sleep "$CLI_IMAGE" 600 >/dev/null || exit 1

as() { # as <admin|writer|lister|keeper> <s3api arguments...>
  local who=$1; shift
  docker exec -e AWS_ACCESS_KEY_ID="demo-$who" -e AWS_SECRET_ACCESS_KEY="demo-$who-not-a-real-secret" \
    -e AWS_DEFAULT_REGION=us-east-1 -e AWS_MAX_ATTEMPTS=1 $CLI \
    aws --endpoint-url "http://$SERVER:8333" --output text s3api "$@" 2>&1
}
check() { # check <ok|denied> <label> <who> <s3api arguments...>
  local want=$1 label=$2 got out; shift 2
  if out=$(as "$@"); then got=ok
  elif grep -qE 'AccessDenied|\(403\)' <<<"$out"; then got=denied
  else got="error: $out"; fi
  [ "$got" = "$want" ] && mark=PASS || { mark=FAIL; fail=1; }
  printf '%s  %-62s %s\n' "$mark" "$label" "$got"
}
in_seconds() { docker exec $CLI date -u -d "+$1 seconds" +%Y-%m-%dT%H:%M:%SZ; }
put() { # put <who> <key> <mode> <until>, prints the version id
  as "$1" put-object --bucket $B --key "$2" --body /tmp/f --checksum-algorithm SHA256 \
    --object-lock-mode "$3" --object-lock-retain-until-date "$4" --query VersionId
}

for _ in $(seq 60); do as admin list-buckets >/dev/null && break; sleep 1; done
docker exec $CLI sh -c 'echo "pretend this is an encrypted backup" > /tmp/f'

echo "== Bucket: Object Lock on, default retention GOVERNANCE 1 day"
check ok "create the bucket with Object Lock" admin create-bucket --bucket $B --object-lock-enabled-for-bucket
check ok "set the default retention" admin put-object-lock-configuration --bucket $B \
  --object-lock-configuration 'ObjectLockEnabled=Enabled,Rule={DefaultRetention={Mode=GOVERNANCE,Days=1}}'
echo "      versioning: $(as admin get-bucket-versioning --bucket $B --query Status)"
out=$(as admin put-bucket-versioning --bucket $B --versioning-configuration Status=Suspended) &&
  { echo "FAIL  versioning could be suspended"; fail=1; } || echo "PASS  versioning cannot be suspended: ${out##*: }"

echo "== The writer uploads, without naming a retention"
V=$(as writer put-object --bucket $B --key full/a.age --body /tmp/f --checksum-algorithm SHA256 --query VersionId)
echo "      retention: $(as admin get-object-retention --bucket $B --key full/a.age --version-id "$V" --query Retention.Mode)"
check denied "writer lists the bucket" writer list-objects-v2 --bucket $B
check denied "writer chooses a retention of its own" writer put-object --bucket $B --key full/x.age --body /tmp/f \
  --checksum-algorithm SHA256 --object-lock-mode GOVERNANCE --object-lock-retain-until-date "$(in_seconds 60)"
check denied "writer reads it back" writer get-object --bucket $B --key full/a.age /tmp/out
check denied "writer deletes the version" writer delete-object --bucket $B --key full/a.age --version-id "$V"
check denied "writer shortens the retention" writer put-object-retention --bucket $B --key full/a.age --version-id "$V" \
  --retention "Mode=GOVERNANCE,RetainUntilDate=$(in_seconds 60)"
check denied "writer deletes without a version" writer delete-object --bucket $B --key full/a.age

echo "== If the backup tool has to list: only below one prefix"
check ok "lister uploads" lister put-object --bucket $B --key host-a/a.age --body /tmp/f --checksum-algorithm SHA256
check ok "lister lists host-a/" lister list-objects-v2 --bucket $B --prefix host-a/
check denied "lister lists full/" lister list-objects-v2 --bucket $B --prefix full/
check denied "lister lists the whole bucket" lister list-objects-v2 --bucket $B

echo "== GOVERNANCE, as the administrator"
check denied "delete the version" admin delete-object --bucket $B --key full/a.age --version-id "$V"
check denied "shorten the retention" admin put-object-retention --bucket $B --key full/a.age --version-id "$V" \
  --retention "Mode=GOVERNANCE,RetainUntilDate=$(in_seconds 60)"
check ok "delete without a version (adds a delete marker)" admin delete-object --bucket $B --key full/a.age
out=$(as admin get-object --bucket $B --key full/a.age /tmp/out) && { echo "FAIL  still visible"; fail=1; } ||
  echo "PASS  a plain GET no longer finds it"
check ok "GET with the version id still works" admin get-object --bucket $B --key full/a.age --version-id "$V" /tmp/out
[ "$(docker exec $CLI sh -c 'sha256sum </tmp/f')" = "$(docker exec $CLI sh -c 'sha256sum </tmp/out')" ] &&
  echo "PASS  the content is unchanged" || { echo "FAIL  the content differs"; fail=1; }
check ok "delete the version with the governance bypass" admin delete-object --bucket $B --key full/a.age \
  --version-id "$V" --bypass-governance-retention

echo "== COMPLIANCE, as the administrator"
V=$(put admin full/b.age COMPLIANCE "$(in_seconds 25)")
check denied "delete the version with the governance bypass" admin delete-object --bucket $B --key full/b.age \
  --version-id "$V" --bypass-governance-retention
check denied "shorten the retention" admin put-object-retention --bucket $B --key full/b.age --version-id "$V" \
  --retention "Mode=COMPLIANCE,RetainUntilDate=$(in_seconds 5)" --bypass-governance-retention
check denied "change it to GOVERNANCE" admin put-object-retention --bucket $B --key full/b.age --version-id "$V" \
  --retention "Mode=GOVERNANCE,RetainUntilDate=$(in_seconds 60)" --bypass-governance-retention
check denied "keeper uploads" keeper put-object --bucket $B --key full/k.age --body /tmp/f --checksum-algorithm SHA256
check denied "keeper shortens the retention" keeper put-object-retention --bucket $B --key full/b.age --version-id "$V" \
  --retention "Mode=COMPLIANCE,RetainUntilDate=$(in_seconds 5)"
check ok "keeper extends it" keeper put-object-retention --bucket $B --key full/b.age --version-id "$V" \
  --retention "Mode=COMPLIANCE,RetainUntilDate=$(in_seconds 30)"
check ok "overwrite the same key (adds a version)" writer put-object --bucket $B --key full/b.age --body /tmp/f \
  --checksum-algorithm SHA256
echo "      versions of full/b.age: $(as admin list-object-versions --bucket $B --prefix full/b.age --query 'length(Versions)')"

echo "== Legal hold"
check ok "put a legal hold on the first version" admin put-object-legal-hold --bucket $B --key full/b.age \
  --version-id "$V" --legal-hold Status=ON
echo "      waiting for the retention to pass"; sleep 32
check denied "retention over, legal hold still on: delete" admin delete-object --bucket $B --key full/b.age --version-id "$V"
check ok "remove the legal hold" admin put-object-legal-hold --bucket $B --key full/b.age \
  --version-id "$V" --legal-hold Status=OFF
check ok "delete the version" admin delete-object --bucket $B --key full/b.age --version-id "$V"

echo "== Checksum"
out=$(as writer put-object --bucket $B --key full/c.age --body /tmp/f \
  --checksum-sha256 AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=)
grep -q BadDigest <<<"$out" && echo "PASS  an upload with the wrong SHA-256 is rejected" ||
  { echo "FAIL  wrong SHA-256: $out"; fail=1; }

echo; [ $fail = 0 ] && echo "All as expected." || echo "Some results differ from what is expected."
exit $fail

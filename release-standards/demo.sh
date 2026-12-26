#!/bin/bash
# Runs inside the container. Every step states what it expects and stops when that is not what happened.
set -uo pipefail
export GIT_AUTHOR_NAME=demo GIT_AUTHOR_EMAIL=demo@example.com GIT_COMMITTER_NAME=demo GIT_COMMITTER_EMAIL=demo@example.com
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=advice.diverging GIT_CONFIG_VALUE_0=false
row() { printf '  %-46s%s\n' "$1" "$2"; }
fail() { echo "NOT AS EXPECTED: $1"; exit 1; } >&2
save() { git add -A; git commit -qm "$1"; }
merge() { git checkout -q "$2"; git merge -q --no-ff -m "Merge $1 into $2" "$1" || fail "merge $1 into $2"; }
tested() { git checkout -q "$1"; if node test.mjs >/dev/null 2>&1; then echo 'tests pass'; else echo 'TESTS FAIL'; fi; }

# Production calculates a fee of 5% and prints it on an invoice.
start() {
  cd "$(mktemp -d)" || exit 1; git init -q -b release
  echo 'export const fee = (dollars) => dollars * 0.05' >fee.mjs
  echo "import { fee } from './fee.mjs'; export const invoice = () => fee(200)" >invoice.mjs
  cat >test.mjs <<'T'
import { existsSync } from 'node:fs'
import { invoice } from './invoice.mjs'
if (invoice() !== 10) process.exit(1)
if (existsSync('quote.mjs') && (await import('./quote.mjs')).quote() !== 5) process.exit(1)
T
  mkdir -p db/migration; echo 'create table orders (id int);' >db/migration/V1__orders.sql
  save 'First version'; git tag v1.0
  for b in uat testing develop; do git branch "$b"; done
}
# A new feature uses the fee as well.
feature() {
  git checkout -q develop
  echo "import { fee } from './fee.mjs'; export const quote = () => fee(100)" >quote.mjs
  echo 'create table quotes (id int);' >db/migration/V2__quotes.sql
  save 'Add quotes'; merge develop testing; merge testing uat
}
# Meanwhile production gets a fix: the fee now takes cents, and the only caller there is changed too.
hotfix() {
  git checkout -q -b hotfix release
  echo 'export const fee = (cents) => Math.round(cents * 0.05) / 100' >fee.mjs
  echo "import { fee } from './fee.mjs'; export const invoice = () => fee(20000)" >invoice.mjs
  save 'Fix rounding of fees'; merge hotfix release; git tag v1.0.1
}

echo '== a hotfix went to release and develop, then uat is merged into release'
start; feature; hotfix; merge hotfix develop
a=$(tested uat); b=$(tested release)
row 'uat, where the feature was accepted' "$a"; row 'release before the merge' "$b"
merge uat release; c=$(tested release)
row 'release after the merge, no conflicts' "$c"
row 'the same files as in uat' "$(git diff --quiet uat release && echo yes || echo no)"
[ "$a/$b/$c" = 'tests pass/tests pass/TESTS FAIL' ] || fail 'pass, pass, fail'

echo '== the same, but release may only move forward to a commit of uat'
start; feature; hotfix
git checkout -q release; if git merge -q --ff-only uat 2>/tmp/e; then fail 'git should refuse'; fi
row 'git merge --ff-only uat' "refused: $(grep -oiE 'not possible to fast-forward' /tmp/e || fail 'the reason')"
merge release develop; merge develop testing; merge testing uat; a=$(tested uat)
row 'uat after the hotfix came down' "$a"; [ "$a" = 'TESTS FAIL' ] || fail 'uat should fail now'
git checkout -q develop; sed -i 's/fee(100)/fee(10000)/' quote.mjs; save 'Quotes use cents'
merge develop testing; merge testing uat; row 'uat after quotes were corrected' "$(tested uat)"
git checkout -q release; git merge -q --ff-only uat || fail 'fast-forward'
row 'release, moved forward' "$(tested release)"
[ "$(git rev-parse uat)" = "$(git rev-parse release)" ] || fail 'the same commit'; row 'the same commit as uat' yes

echo '== uat was accepted on Thursday, and somebody merged into it afterwards'
start; feature; git tag accepted-1 uat
git checkout -q develop; echo 'export const beta = 1' >beta.mjs; save 'Try a new menu'; merge develop testing; merge testing uat
list() { git log --reverse --no-merges --format=%s "$1" | paste -sd ',' - | sed 's/,/, /g'; }
row 'accepted' "$(list release..accepted-1)"; row 'released from the branch uat' "$(list release..uat)"
[ "$(list release..uat)" = 'Add quotes, Try a new menu' ] || fail 'two changes'

echo '== the pipeline runs the linter with --fix'
start; git checkout -q develop
echo 'export default [{ rules: { "prefer-const": "error" } }]' >eslint.config.mjs
echo 'let rate = 5; console.log(rate)' >rate.mjs; save 'Add a rate'
eslint rate.mjs >/dev/null; a=$?; eslint --fix rate.mjs >/dev/null; b=$?
row 'eslint' "exit $a"; row 'eslint --fix' "exit $b"; row 'the file in the pipeline' "$(cat rate.mjs)"; row 'the file in the commit' "$(git show HEAD:rate.mjs)"
[ "$a$b" = 10 ] && git show HEAD:rate.mjs | grep -q '^let' || fail 'only --fix is green, and the commit is unchanged'

echo '== rollback commands, as written in the standard'
start; feature; merge uat release
git revert --no-edit HEAD >/tmp/o 2>&1 && fail 'revert should fail'; row 'git revert <the merge>' "$(grep -oE 'is a merge but no -m option was given' /tmp/o)"
git revert --no-edit -m 1 HEAD >/dev/null 2>&1 || fail 'revert -m 1'; row 'git revert -m 1 <the merge>' "works on the code; $([ -e db/migration/V2__quotes.sql ] || echo 'V2__quotes.sql is gone from the repository, not from the database')"
docker rollback web >/tmp/o 2>&1 && fail 'no such command'; row 'docker rollback web' "$(grep -oE 'unknown command.*|is not a docker command.*' /tmp/o)"; [ -s /tmp/o ] || fail 'a message'

check() { echo "-- $1"; bash /demo/check-release.sh "$2" | sed 's/^/  /'; [ "${PIPESTATUS[0]}" = "$3" ] || fail "exit $3"; }
echo '== check-release.sh'
start; feature; git tag accepted-1 uat; check 'all is well' accepted-1 0
git checkout -q uat; echo 'export const beta = 1' >beta.mjs; save 'Try a new menu'; check 'uat moved on after it was accepted' uat 1
start; feature; git tag accepted-1 uat; hotfix; check 'a hotfix is only in production' accepted-1 1
start; git checkout -q uat; echo 'create table orders (id bigint);' >db/migration/V1__orders.sql; save 'Bigger ids'; git tag accepted-1; check 'an old migration was edited' accepted-1 1
start; feature; git tag accepted-1 uat; git tag -d v1.0 >/dev/null; check 'nobody knows what is running' accepted-1 1
start; git checkout -q uat; rm db/migration/V1__orders.sql; save 'Delete V1'; git tag accepted-1; check 'a migration was deleted' accepted-1 1
start; git checkout -q uat
mv db/migration/V1__orders.sql original.sql && ln -s ../../original.sql db/migration/V1__orders.sql || fail 'create symlink'
save 'Replace V1 with a link'; git tag accepted-1; check 'same contents behind a symbolic link' accepted-1 1

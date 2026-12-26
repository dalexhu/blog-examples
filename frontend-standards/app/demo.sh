#!/bin/bash
# Runs inside the container. Every step states what it expects and stops when that is not what happened.
set -uo pipefail
row() { printf '  %-56s%s\n' "$1" "$2"; }
fail() { echo "NOT AS EXPECTED: $1"; cat /tmp/out 2>/dev/null; exit 1; } >&2
passes() { "${@:2}" >/tmp/out 2>&1 || fail "$1"; row "$1" passes; }
stops() { # text, what the output must contain, command
  "${@:3}" >/tmp/out 2>&1 && fail "$1 (it passed)"; grep -qE "$2" /tmp/out || fail "$1 (another error)"; row "$1" "stops: $(grep -oE "$2" /tmp/out | head -1)"; }
clean() { git reset -q --hard start && git clean -fdq src; }
npm run -s prepare >/dev/null 2>&1 || true
git init -q && git add . && git commit -qm start --no-verify && git tag start && npm run -s prepare
passes 'the project as it is, npm run check' npm run -s check

echo '== two sets of rules, one mistake'
cat > src/label.ts <<'T'
import { findUser } from './user.ts'

export const label = (id: number) => findUser(id).name
T
passes 'lint:dev' npm run -s lint:dev
passes 'types:dev (strict is off)' npm run -s types:dev
stops 'types (strict is on)' "Object is possibly 'undefined'" npm run -s types
stops 'opening user 2' 'TypeError: Cannot read properties of undefined' node -e "import('./src/label.ts').then(m => m.label(2))"
git add src; passes 'the commit hook, which only lints' git commit -qm label
clean

echo '== a warning does not stop anything'
echo "console.log('here')" > src/debug.ts
passes 'eslint src' npx eslint src
stops 'eslint src --max-warnings 0' 'too many warnings' npx eslint src --max-warnings 0
clean

echo '== the hook looks at the files in the commit, not at the ones that use them'
sed -i 's/name/fullName/' src/user.ts; git add src
passes 'rename a field in user.ts, commit' git commit -qm rename
stops 'npm run check afterwards' "src/page.ts.*error TS2339" npm run -s check
clean

echo '== half of a file is staged'
half() {
  echo "export const ready = 1" >> src/page.ts; git add src/page.ts
  echo "export const notYet = 2" >> src/page.ts; git commit -qm half >/tmp/out 2>&1 || fail 'commit'
  git show HEAD:src/page.ts | grep -q ready || fail 'the staged half is missing'
  grep -q notYet src/page.ts || fail 'the other half is gone from the disk'
  row "$1" "$(git show HEAD:src/page.ts | grep -q notYet && echo 'both halves are committed' || echo 'only the staged half is committed')"; }
printf 'npx eslint --fix src && npx prettier --write src && git add src\n' > .husky/pre-commit; half 'eslint --fix, prettier, git add'; clean
half 'lint-staged'; clean

echo '== ways around the hook'
echo 'debugger' > src/debug.ts; git add src
stops 'commit a debugger statement' "Unexpected 'debugger' statement" git commit -qm debug
chmod -x .husky/pre-commit
stops 'the same, .husky/pre-commit not executable' "Unexpected 'debugger' statement" git commit -qm debug
passes 'the same with --no-verify' git commit -qm debug --no-verify
clean
git clone -q /app /tmp/fresh 2>/dev/null; cd /tmp/fresh; echo 'debugger' > src/debug.ts; git add src
passes 'in a fresh clone, before npm install' git commit -qm debug
ln -s /app/node_modules node_modules; stops 'npm run check there' "Unexpected 'debugger' statement" npm run -s check
cd /app

echo '== a Windows editor saves page.ts with CRLF, nothing else changed'
crlf() { sed -i 's/$/\r/' src/page.ts; git add src/page.ts 2>/dev/null; row "$1" "$(git diff --cached --numstat -- src/page.ts | awk '{n=$1+$2} END {print n+0}') changed lines"; clean; }
crlf 'without .gitattributes'
printf '* text=auto eol=lf\n' > .gitattributes; git add .gitattributes; git commit -qm eol --no-verify; git tag -f start >/dev/null
crlf 'with "* text=auto eol=lf"'

echo '== strict rules for a project that already has 3 violations'
for i in 1 2 3; do echo "export const old$i = (x: any) => x"; done > src/old.ts
stops 'eslint' '3 problems' npx eslint src
passes 'eslint --suppress-all, writes a list of the 3' npx eslint src --suppress-all
passes 'eslint' npx eslint src
echo 'export const fresh = (x: any) => x' > src/fresh.ts
stops 'eslint, one new violation in another file' '1 problem' npx eslint src
rm src/fresh.ts; sed -i '1d' src/old.ts
stops 'eslint, one old violation fixed' 'suppressions left that do not occur anymore' npx eslint src
passes 'eslint --prune-suppressions, the list is now 2' npx eslint src --prune-suppressions
grep -q '"count": 2' eslint-suppressions.json || fail 'the list was not shortened'
cp eslint-suppressions.json /tmp/baseline.json
sed -i '1d' src/old.ts
echo 'export const replacement = (x: any) => x' >> src/old.ts
passes 'same file, same rule, one old any replaced by a new one' npx eslint src
passes 'the count is still two' node check-suppressions.mjs /tmp/baseline.json
echo 'export const another = (x: any) => x' >> src/old.ts
stops 'a third any in the same file' 'problem' npx eslint src
passes 'regenerating the list hides the increase' npx eslint src --suppress-all
stops 'compare with the original list' 'suppression budget exceeded' node check-suppressions.mjs /tmp/baseline.json

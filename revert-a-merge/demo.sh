set -eu
export GIT_AUTHOR_NAME=demo GIT_AUTHOR_EMAIL=demo@example.com GIT_COMMITTER_NAME=demo GIT_COMMITTER_EMAIL=demo@example.com
git config --global init.defaultBranch main; git config --global advice.mergeConflict false
row() { printf '%-50s%s\n' "$1" "$2"; }
files() { git ls-tree --name-only "$1" | xargs; }
commit() { echo "$2" > "$1"; git add "$1"; git commit -qm "$3"; }
# main has app.txt. The branch adds export.txt and button.txt. It is merged, and the merge is reverted.
start() {
  rm -rf /repo; mkdir /repo; cd /repo; git init -q
  commit app.txt 1 'app'
  git switch -qc feature; commit export.txt 'has a bug' 'add export'; commit button.txt ok 'add button'
  git switch -q main; commit other.txt 1 'other work'
  if [ "${1:-merge}" = squash ]; then
    git merge -q --squash feature >/dev/null 2>&1; git commit -qm 'feature'; git revert --no-edit HEAD >/dev/null
  else
    git merge -q --no-ff -m 'merge feature' feature; git revert --no-edit -m 1 HEAD >/dev/null
  fi
}
fix() { git switch -q feature; commit "${1:-export.txt}" fixed 'fix export'; git switch -q main; }
try() { "$@" >/tmp/out 2>&1 && echo ok || grep -m1 -E 'CONFLICT|error|fatal' /tmp/out | sed -E 's/[0-9a-f]{40}/<id>/; s/  Version.*//'; }

echo '== reverting a merge without -m'
start; git reset -q --hard HEAD~1; row 'git revert <merge>' "$(try git revert --no-edit HEAD)"
echo '== merged, then reverted'
start; row 'files on main' "$(files main)"
row 'commits git still wants to merge' "$(git log --oneline main..feature | wc -l | tr -d ' ')"
row 'git merge feature' "$(git merge feature 2>&1)"
echo '== the branch is repaired in a new file, and merged again'
start; fix fix.txt; row 'git merge feature' "$(try git merge -m again feature)"; row 'files on main' "$(files main)"
echo '== the branch is repaired in export.txt, and merged again'
start; fix; row 'git merge feature' "$(try git merge -m again feature)"
echo '== the reverted main is merged into the branch'
start; git switch -q feature; row 'git merge main' "$(try git merge -m sync main)"; row 'files on feature' "$(files feature)"
echo '== revert the revert first, then merge'
start; fix; git revert --no-edit HEAD >/dev/null; row 'git merge feature' "$(try git merge -m again feature)"
row 'files on main' "$(files main)"; row 'export.txt' "$(cat export.txt)"
echo '== or make new commits of the branch, and merge those'
start; fix; git switch -q feature
# A later date, because commits with the same content and the same second would get the same id again.
GIT_COMMITTER_DATE='2030-01-01T00:00:00Z' git rebase -q --force-rebase "$(git merge-base feature main)~2"; git switch -q main
row 'git merge feature' "$(try git merge -m again feature)"; row 'files on main' "$(files main)"; row 'export.txt' "$(cat export.txt)"
echo '== it was a squash merge'
start squash; fix; row 'git merge feature' "$(try git merge -m again feature)"; row 'files on main' "$(files main)"; row 'export.txt' "$(cat export.txt)"

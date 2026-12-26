#!/bin/bash
# May this commit go to production? Reads the repository, changes nothing.
# Usage: check-release.sh <commit> [production branch, default: release]
set -uo pipefail
commit=$(git rev-parse --verify --quiet "$1^{commit}") || { echo "NO   unknown commit: $1"; exit 2; }
live=${2:-release}
git rev-parse --verify --quiet "$live^{commit}" >/dev/null || { echo "NO   unknown branch: $live"; exit 2; }
bad=0
no() { echo "NO   $1"; bad=1; }
yes() { echo "ok   $1"; }

if git merge-base --is-ancestor "$live" "$commit"; then yes 'contains everything that is in production'
else no "lacks what is only in production: $(git log --no-merges --format=%s "$commit..$live" | paste -sd ';' -)"; fi

accepted=$(git tag --points-at "$commit" 'accepted-*' | head -1)
if [ -n "$accepted" ]; then yes "this very commit was accepted: $accepted"
else no 'nobody accepted this commit'; fi

changed=$(git diff --name-only --no-renames --diff-filter=MDT "$live" "$commit" -- db/migration | paste -sd ' ' -)
[ "$?" -eq 0 ] || { echo 'NO   cannot compare migrations'; exit 2; }
if [ -z "$changed" ]; then yes 'existing migration files match the production branch'
else no "an existing migration was edited, deleted or replaced: $changed"; fi

running=$(git tag --points-at "$live" 'v*' | head -1)
if [ -n "$running" ]; then yes "the version to go back to: $running"
else no 'production has no version tag, so there is nothing to go back to'; fi

echo "     brings: $(git log --reverse --no-merges --format=%s "$live..$commit" | paste -sd ';' - | sed 's/;/; /g')"
echo "     new migrations: $(git diff --name-only --no-renames --diff-filter=A "$live" "$commit" -- db/migration | paste -sd ' ' - | grep . || echo none)"
exit $bad

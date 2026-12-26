#!/bin/bash
# What a frontend toolchain stops, and what it lets through. Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
image=frontend-standards-demo-$$
out=$(mktemp -d)
trap 'docker image rm -f "$image:app" "$image:vue" >/dev/null 2>&1 || true; rm -rf "$out"' EXIT

# The two projects do not depend on each other, so they run at the same time.
one() { docker build -q --build-arg project="$1" -t "$image:$1" . >/dev/null && docker run --rm "$image:$1"; }
one app >"$out/app" 2>&1 & app=$!
one vue >"$out/vue" 2>&1 & vue=$!
failed=0
echo '# TypeScript: rules, hooks and line endings'
wait "$app" || failed=1
cat "$out/app"
echo
echo '# Vue: components, names and folders'
wait "$vue" || failed=1
cat "$out/vue"
exit "$failed"

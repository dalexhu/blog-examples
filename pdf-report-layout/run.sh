#!/bin/sh
# A report that is hard to read, the same one following a few rules, and a script that tells them apart.
# Needs only Docker. "./run.sh folder" also keeps the PDFs there.
set -eu
cd "$(dirname "$0")"
tag="pdf-report-layout-$$"
trap 'docker rmi -f "$tag" >/dev/null 2>&1 || true' EXIT
docker build -q -t "$tag" . >/dev/null
if [ $# -gt 0 ]; then
  mkdir -p "$1"
  docker run --rm -e OUT=/out -v "$(cd "$1" && pwd):/out" "$tag"
else
  docker run --rm "$tag"
fi

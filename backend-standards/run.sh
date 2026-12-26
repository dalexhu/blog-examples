#!/bin/sh
# Rules from a backend coding standard that look right and go wrong. Needs only Docker.
set -eu
cd "$(dirname "$0")"
tag="backend-standards-$$"
trap 'docker rmi -f "$tag" >/dev/null 2>&1 || true' EXIT
echo "building (the first run downloads the libraries)" >&2
docker build -q -t "$tag" . >/dev/null
docker run --rm "$tag"

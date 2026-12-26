#!/bin/sh
# What tests find when they follow a testing standard to the letter. Needs only Docker.
set -eu
cd "$(dirname "$0")"
tag="testing-standards-$$"
trap 'docker rmi -f "$tag" >/dev/null 2>&1 || true' EXIT
echo "building (the first run downloads the libraries)" >&2
docker build -q -t "$tag" . >/dev/null
docker run --rm "$tag"

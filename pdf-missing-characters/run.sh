#!/bin/sh
# Characters that vanish from a PDF without an error. Needs only Docker.
set -eu
cd "$(dirname "$0")"
TAG="zlab-pdf-$$"
trap 'docker rmi -f "$TAG" >/dev/null 2>&1 || true' EXIT
docker build -q -t "$TAG" . >/dev/null
docker run --rm "$TAG"

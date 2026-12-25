#!/bin/sh
# Measure one growing function and its tidied version in a throwaway Python container.
set -eu
cd "$(dirname "$0")"
IMAGE="${IMAGE:-python:3.13-slim}"
docker run --rm -i --name "zlab-messier-$$" -v "$PWD:/src:ro" -w /src -e PYTHONDONTWRITEBYTECODE=1 \
  "$IMAGE" sh -euc 'pip install -q --disable-pip-version-check --root-user-action=ignore radon==6.0.1; python show.py; python show_principles.py'

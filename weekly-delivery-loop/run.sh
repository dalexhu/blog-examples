#!/bin/sh
# Weekly releases: wait for everything, or leave on time? Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD:/src:ro" -w /src "${IMAGE:-python:3.13-slim}" python plan.py

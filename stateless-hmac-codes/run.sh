#!/bin/sh
# What a verification code without storage can and cannot do. Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD/codes.py:/codes.py:ro" python:3.13-slim python /codes.py

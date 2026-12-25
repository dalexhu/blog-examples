#!/bin/sh
# Who was on the server? Needs only Docker.
set -eu
cd "$(dirname "$0")"
docker run --rm -v "$PWD/demo.sh:/demo.sh:ro" alpine:3.22 sh /demo.sh

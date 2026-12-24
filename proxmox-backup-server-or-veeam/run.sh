#!/bin/sh
# Builds the image, runs the demo once, removes the container and the image.
set -eu
cd "$(dirname "$0")"
IMG=zlab-virt-pbs-demo
trap 'docker rm -f $IMG >/dev/null 2>&1 || true; docker rmi $IMG >/dev/null 2>&1 || true' EXIT
docker build -q --platform linux/amd64 -t $IMG . >/dev/null
docker run --rm --name $IMG --platform linux/amd64 --tmpfs /run -v "$PWD/demo.sh:/demo.sh:ro" $IMG bash /demo.sh

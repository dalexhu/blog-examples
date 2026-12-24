#!/bin/sh
set -eu
cd "$(dirname "$0")"
docker run --rm --name zlab-virt-qemu-img -v "$PWD/demo.sh:/demo.sh:ro" alpine:3.21 sh /demo.sh

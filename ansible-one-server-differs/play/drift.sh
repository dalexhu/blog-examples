#!/bin/sh
# Dry run for a scheduler: prints the servers that differ, exits 1 if any do, 2 if the run itself failed.
out=$(ansible-playbook site.yml --check --diff 2>&1) || { echo "$out"; exit 2; }
echo "$out" | sed -E "s/ +:/:/; s/ +/ /g" | grep -E "^[^ ]+: .*changed=[1-9]" || exit 0
exit 1

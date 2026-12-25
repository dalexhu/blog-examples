# Ansible: what it does for a few servers, and where all green is wrong

Four containers: one control node and three web servers, connected over real
SSH. The script runs small playbooks against them and prints what changed. It
shows:

- a script and a playbook, each run twice
- a change made by hand, found with `--check --diff` and put right
- `validate`, which keeps a broken configuration off the server
- a bad release to all servers at once, one at a time, and in batches of two,
  with and without `max_fail_percentage: 0`
- traps: commands skipped by `--check`, a handler that never ran, something
  deleted from the playbook but not from the server, a password in `--diff`

## Requirements

Docker, and internet access for the image and packages. No port is opened on
the host. Tested on an arm64 Mac with ansible-core 2.22.1; 2.18.6 is used only
to compare what `--diff` prints.

## Run

    ./run.sh          # about 45 seconds, plus a minute or so for the first build

## Expected output

    == A script that appends, run twice
      lines in the file: 2

    == The playbook, first run
    web1: ok=4 changed=3 failed=0
    web2: ok=4 changed=3 failed=0
    web3: ok=4 changed=3 failed=0

    == The playbook, second run
    web1: ok=3 changed=0 failed=0
    web2: ok=3 changed=0 failed=0
    web3: ok=3 changed=0 failed=0

    == Someone edits web2 by hand; --check --diff finds it
    - keepalive_timeout 5;
    + keepalive_timeout 65;
    web1: ok=3 changed=0
    web2: ok=4 changed=2
    web3: ok=3 changed=0
      on web2, still: keepalive_timeout 5
    web1: ok=3 changed=0 failed=0
    web2: ok=4 changed=2 failed=0
    web3: ok=3 changed=0 failed=0
      on web2, now:   keepalive_timeout 65

    == A configuration with a syntax error never reaches the server
      fatal: [web2] failed to validate fatal: [web3] failed to validate fatal: [web1] failed to validate
      web1: version 1 (200)
      web2: version 1 (200)
      web3: version 1 (200)

    == A bad release, all servers at once
    web1: ok=2 changed=2 failed=1
    web2: ok=2 changed=2 failed=1
    web3: ok=2 changed=2 failed=1
      web1: version 2 (500)
      web2: version 2 (500)
      web3: version 2 (500)

    == The same bad release, one server at a time
    web1: ok=2 changed=2 failed=1
      web1: version 2 (500)
      web2: version 1 (200)
      web3: version 1 (200)

    == Two at a time, and only web1 fails: the rest goes on
    web1: ok=2 changed=2 failed=1
    web2: ok=3 changed=2 failed=0
    web3: ok=3 changed=2 failed=0
      web1: version 2 (500)
      web2: version 2 (200)
      web3: version 2 (200)

    == The same, with max_fail_percentage: 0
    web1: ok=2 changed=2 failed=1
    web2: ok=3 changed=2 failed=0
      web1: version 2 (500)
      web2: version 2 (200)
      web3: version 1 (200)

    == Trap: --check skips commands
      --check: web1: ok=0 changed=0 failed=0
      1st run: web1: ok=1 changed=1 failed=0
      2nd run: web1: ok=1 changed=1 failed=0

    == Trap: the handler that never ran
      a later step fails: web1: ok=1 changed=1 failed=1
      fixed, run again:   web1: ok=2 changed=0 failed=0
      in the file: version 3; served: version 1
      with --force-handlers: web1: ok=2 changed=2 failed=1
      in the file: version 3; served: version 3

    == Trap: deleted from the playbook, still on the server
    web1: ok=2 changed=0 failed=0
      still there: old-sync
    web1: ok=3 changed=1 failed=0
      after state: absent: report

    == Trap: --diff can print a password that Vault keeps encrypted
      in Git:                           $ANSIBLE_VAULT
      ansible-core 2.18.6:              +DB_PASSWORD=not-a-real-one
      ansible-core 2.22.1:              +DB_PASSWORD=$REDACTED$
      ansible-core 2.18.6, diff: false: (not shown)

The order of the servers in the `failed to validate` line can vary.

## Notes

- `play/site.yml` is the everyday playbook, `play/release.yml` the release with
  a check of the page after each change.
- The containers have no systemd; Ansible uses the init script of nginx.
- The demo logs in as root and doesn't check host keys, because the servers are
  new on every run. Don't do either on real servers.
- The password is made up.

## Clean up

The script removes its containers and network when it ends, also after an error.
The image stays, so the next run starts faster:

    docker rmi zlab-ans-node

If the script was killed:

    docker rm -fv zlab-ans-ctl zlab-ans-web1 zlab-ans-web2 zlab-ans-web3; docker network rm zlab-ans-net

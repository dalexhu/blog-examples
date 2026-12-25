# Ansible: what it does for a few servers

Four containers: one control node and three web servers, connected over real
SSH. The script runs small playbooks against them and prints what changed. It
shows:

- a script and a playbook, each run twice
- a change made by hand, found with `--check --diff` and put right
- a daily check for such changes, and why the exit code isn't enough
- a difference on purpose, in `host_vars`
- `validate`, which keeps a broken configuration off the server
- a bad release to all servers at once and one at a time, and the way back
- a lost server, replaced by an empty one

The second part, about runs that look fine and aren't, is in
[ansible-green-but-wrong](../ansible-green-but-wrong/).

## Requirements

Docker, and internet access for the image and packages. No port is opened on
the host. Tested on an arm64 Mac with ansible-core 2.22.1.

## Run

    ./run.sh          # under a minute, plus a minute or so for the first build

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

    == A daily check needs more than the exit code
      web2 is different again, and --check exits with 0
    web2: ok=4 changed=2 unreachable=0 failed=0 skipped=0 rescued=0 ignored=0 
      drift.sh exits with 1
      put right, drift.sh exits with 0

    == A difference on purpose: host_vars/web3.yml
    web1: ok=3 changed=0 failed=0
    web2: ok=3 changed=0 failed=0
    web3: ok=4 changed=2 failed=0
      web1: keepalive_timeout 65
      web2: keepalive_timeout 65
      web3: keepalive_timeout 25
      drift.sh exits with 0

    == A configuration with a syntax error never reaches the server
      fatal: [web1] failed to validate fatal: [web3] failed to validate fatal: [web2] failed to validate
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
      back to the old version:
    web1: ok=3 changed=2 failed=0
    web2: ok=2 changed=0 failed=0
    web3: ok=2 changed=0 failed=0
      web1: version 1 (200)
      web2: version 1 (200)
      web3: version 1 (200)

    == web2 is lost; an empty machine takes its place
      before: no answer
    web1: ok=3 changed=0 failed=0
    web2: ok=4 changed=3 failed=0
    web3: ok=3 changed=0 failed=0
      web1: version 1 (200)
      web2: version 1 (200)
      web3: version 1 (200)

The order of the servers in the `failed to validate` line can vary.

## Notes

- `play/site.yml` is the everyday playbook, `play/release.yml` the release with
  a check of the page after each change, `play/drift.sh` the daily check.
- The containers have no systemd; Ansible uses the init script of nginx.
- The demo logs in as root and doesn't check host keys, because the servers are
  new on every run. Don't do either on real servers.

## Clean up

The script removes its containers and network when it ends, also after an error.
The image stays, so the next run starts faster:

    docker rmi zlab-ans-node

If the script was killed:

    docker rm -fv zlab-ans-ctl zlab-ans-web1 zlab-ans-web2 zlab-ans-web3; docker network rm zlab-ans-net

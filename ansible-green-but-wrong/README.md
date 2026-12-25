# Ansible: runs that look fine, and didn't do the job

Four containers: one control node and three web servers, connected over real
SSH. The script repeats nine cases:

- one failure in a batch, with and without `max_fail_percentage: 0`
- commands skipped by `--check`, and a later step that needs their output
- a handler that never ran, so the old configuration is still served
- something deleted from the playbook but not from the server
- a typo in a group name, and one in a variable name
- a backup that failed inside a pipe
- a server that was off during the run
- a password in the output of `--diff`

The first part is in [ansible-one-server-differs](../ansible-one-server-differs/).

## Requirements

Docker, and internet access for the image and packages. No port is opened on
the host. Tested on an arm64 Mac with ansible-core 2.22.1; 2.18.6 is used only
to compare what `--diff` prints.

## Run

    ./run.sh          # under a minute, plus a minute or so for the first build

## Expected output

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

    == --check skips commands
      --check: web1: ok=0 changed=0 failed=0
      1st run: web1: ok=1 changed=1 failed=0
      2nd run: web1: ok=1 changed=1 failed=0
      a later step needs the output:
        without check_mode: false: fatal: [web1]
        with check_mode: false:    web1: ok=2 changed=1 failed=0

    == The handler that never ran
      a later step fails: web1: ok=1 changed=1 failed=1
      fixed, run again:   web1: ok=2 changed=0 failed=0
      in the file: version 3; served: version 1
      with --force-handlers: web1: ok=2 changed=2 failed=1
      in the file: version 3; served: version 3

    == Deleted from the playbook, still on the server
    web1: ok=2 changed=0 failed=0
      still there: old-sync
    web1: ok=3 changed=1 failed=0
      after state: absent: report

    == A group name with a typo
      [WARNING]: Could not match supplied host pattern, ignoring: webs
      skipping: no hosts matched
      exit code: 0

    == A variable name with a typo, and a default
    web1: ok=1 changed=1 failed=0
      wanted 20, got: 65

    == A backup that failed inside a pipe
      plain:    web1: ok=1 changed=1 failed=0, size of the backup: 0 bytes
      pipefail: web1: ok=0 changed=0 failed=1

    == One server is switched off during the run
    web1: ok=3 changed=2 failed=0
    web2: ok=3 changed=2 failed=0
    web3: ok=0 changed=0 unreachable=1 failed=0
      exit code: 4
      web1: version 4 (200)
      web2: version 4 (200)
      web3: version 1 (200)

    == --diff can print a password that Vault keeps encrypted
      in Git:                           $ANSIBLE_VAULT
      ansible-core 2.18.6:              +DB_PASSWORD=not-a-real-one
      ansible-core 2.22.1:              +DB_PASSWORD=$REDACTED$
      ansible-core 2.18.6, diff: false: (not shown)

## Notes

- The containers have no systemd; Ansible uses the init script of nginx.
- The demo logs in as root and doesn't check host keys, because the servers are
  new on every run. Don't do either on real servers.
- The password is made up.

## Clean up

The script removes its containers and network when it ends, also after an error.
The image stays, so the next run starts faster:

    docker rmi zlab-ansg-node

If the script was killed:

    docker rm -fv zlab-ansg-ctl zlab-ansg-web1 zlab-ansg-web2 zlab-ansg-web3; docker network rm zlab-ansg-net

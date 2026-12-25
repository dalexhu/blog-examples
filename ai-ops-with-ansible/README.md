# An assistant changes the playbook, a pipeline runs it

Four containers: the assistant's desk, a pipeline machine and two servers. The
assistant can push to a Git repository and nothing else. Only the pipeline
machine has keys to the servers. The run shows:

1. the assistant can't log in to a server or start the pipeline
2. a commit gets a preview (`--check --diff`), and is applied only after approval
3. approval belongs to one commit, so a later change is refused
4. a preview runs code too: a task with `check_mode: false`, or a `lookup` in a variable
5. what changes when previews use an account that can only read

`bin/pipeline` is a small stand-in for your CI system.

## Requirements

Docker, and internet access to build the image. No port is opened.

## Run

    ./run.sh

It takes about 15 seconds, and a minute more the first time.

## Expected output

    == The assistant has no way into the servers
      root@web1: Permission denied (publickey,password).
      fatal: unrecognized command 'pipeline apply main'
    ...
    == Approved, then changed once more
      refused: this commit is not approved
      on web1: keepalive_timeout 65;
    ...
    == Even a value in group_vars can run a command, on the pipeline machine
     full account:
      web1: changed=0 failed=0
      web2: changed=0 failed=0
      on web1: nothing written
      on the pipeline machine: the key to the servers can be read
     read-only account:
      ...
      on the pipeline machine: no access to the key

## Clean up

The containers, the network and the image built here are removed when the script
ends. The keys only ever exist inside the containers. `debian:13-slim` stays.

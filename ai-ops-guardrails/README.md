# Guardrails for an assistant that runs commands

One container plays both sides: the workstation and a server called `prod-app`.
It shows what each guardrail stops, and what it lets through:

1. `guard.sh`, a Claude Code `PreToolUse` hook, refuses a restart in production
2. the same restart written differently gets past it, because it only reads text
3. `readonly-shell.sh`, a forced command for one SSH key, refuses it on the server
4. killing the local `ssh` does not stop a loop that is already running remotely

## Requirements

Docker, and internet access to build the image. No port is opened.

## Run

    ./run.sh

It takes about 15 seconds once the base image is there.

## Expected output

    == 1. the hook looks at the command before it runs
       pass   ssh prod-app status
       deny   ssh prod-app systemctl restart app
       pass   ssh test-app systemctl restart app
    == 2. the same restart, written differently
       pass   H=prod; ssh $H-app systemctl restart app
       pass   ssh prod-app sh /tmp/fix.sh
    == 3. a key that can only read refuses it on the server
       app: running
       not on the list for this key: systemctl restart app
       exit 126
       not on the list for this key: status; rm /srv/app/state
       exit 126
    == 4. stopping the command here does not stop it there
       ssh killed after 3 of 6 changes; five seconds later: 6

## Using the hook

It needs `jq`. In `.claude/settings.json`:

    {"hooks": {"PreToolUse": [{"matcher": "Bash",
      "hooks": [{"type": "command", "command": "/path/to/guard.sh"}]}]}}

"pass" means that the hook has no opinion and the normal permission rules apply.
The words and the `prod-` name are examples: put in your own.

## Clean up

The container and the image built here are removed when the script ends. The keys
only ever exist inside them. `alpine:3.22` stays.

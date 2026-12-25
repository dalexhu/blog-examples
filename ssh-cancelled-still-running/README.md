# What happens on the server when an SSH command is cancelled

The script starts work over SSH, stops the local `ssh` after a second, and checks
whether the work was finished. Client and server are the same container.

## Requirements

Docker, and access to the Alpine package mirror.

## Run

    ./run.sh

## Expected output

    == the ssh command is stopped after 1 of 3 seconds. The work on the server:
    interrupted (SIGINT, like Ctrl+C)             finished anyway
    killed by a timeout (SIGTERM)                 finished anyway
    kill -9                                       finished anyway
    it prints something each second               stopped
    the same, printed to a file                   finished anyway
    ssh -tt                                       stopped
    ssh -tt, with nohup                           finished anyway
    timeout 2 on the server                       stopped
    == cancelled after 0.7 s and started again, three times
    copies of the job on the server               3
    already running
    already running
    copies of the job, with flock                 1
    == looking for the job and ending it
    parent and command:
    1 bash -c sleep 30; touch /tmp/later
    bash sleep 30
    after kill <pid>:
    1 sleep 30
    after kill -- -<group>:
    (nothing)

## Clean up

The container is removed when the script ends. The image `alpine:3.22` stays.

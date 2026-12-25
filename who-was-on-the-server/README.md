# Who was on the server?

One SSH server, two people, one account. The demo compares what the log says when everybody
shares a key and when each person has their own. Then only a bastion's key is accepted, and only
from the bastion's address. The addresses 127.0.0.1 and 127.0.0.2 stand for different computers.

It doesn't install JumpServer, which needs far more memory. It shows the problem that a bastion solves.

## Requirements

Docker, and internet access to install OpenSSH inside the container.

## Run

    ./run.sh

## Expected output

The fingerprints are different every time.

    == one key for everybody, from the same office address
       Accepted publickey for ops from 127.0.0.1: ED25519 SHA256:Z4ua67nb...
       Accepted publickey for ops from 127.0.0.1: ED25519 SHA256:Z4ua67nb...
       which of the two lines was Ben? The log cannot say.
    == a key for each person, same account
       Accepted publickey for ops from 127.0.0.1: ED25519 SHA256:JXAyXrq4...
       Accepted publickey for ops from 127.0.0.1: ED25519 SHA256:lG8XYa72...
       ann is SHA256:JXAyXrq4...
       ben is SHA256:lG8XYa72...
       lines in the log that mention the deleted file: 0
    == only the bastion's key is left, and only from its address
       through the bastion            : let in
       Ann's old key, straight in     : refused
       a stolen bastion key, elsewhere: refused

## Clean up

The container and its keys are removed when it ends. The image `alpine:3.22` stays.

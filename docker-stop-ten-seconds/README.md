# What docker stop does to a running server

A small server gets a request that takes 2 seconds, and is stopped as soon as the
request has arrived. The script starts it in different ways and shows how long
stopping took, the exit code, and whether the request was answered.

## Requirements

Docker, bash and curl. The servers use free ports on 127.0.0.1.

## Run

    ./run.sh

## Expected output

    started with                                stopping took code      the open request
    no handler                                  about 10 s    exit 137  answered
    no handler, --init                          at once       exit 143  lost
    handler                                     about 2 s     exit 0    answered
    handler, sh -c "node ..."                   about 2 s     exit 0    answered
    handler, sh -c "node ... | tee log"         about 10 s    exit 137  answered
    handler, start.sh                           about 10 s    exit 137  answered
    handler, start.sh with exec                 about 2 s     exit 0    answered
    handler, start.sh, --init                   at once       exit 143  lost
    handler, npm start                          about 2 s     exit 0    answered
    handler, a request of 14 s                  about 10 s    exit 137  lost
    the same, --stop-timeout 20                 about 14 s    exit 0    answered

## Clean up

The containers are removed when the script ends. The image `node:24-alpine` stays.

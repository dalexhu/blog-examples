# nginx and a container whose address has changed

The script recreates a container behind nginx, makes sure that it gets a new
address, and gives the old address to another container. Then it compares:

- `proxy_pass http://app`: keeps the old address until nginx reloads
- a variable in the same file as the line above: keeps it as well
- a variable with `resolver ... valid=5s`: correct after a few seconds
- a variable without `valid=`: keeps it for up to ten minutes
- an `upstream` with `resolve`: correct after a few seconds

`fixed.conf` has the first two, `dynamic.conf` the others.

## Requirements

Docker. No port is opened.

## Run

    ./run.sh

It takes about 20 seconds once both images are there.

## Expected output

    == app is recreated, and another container now has its old address
       name in proxy_pass       other / 200
       variable, same file      other / 200
       variable, valid=5s       app / 200
       variable, no valid=      other x60
       upstream with resolve    app / 200
    == the other container is gone: nobody answers at the old address
       name in proxy_pass       504
       variable, same file      504
       variable, valid=5s       app / 200
       variable, no valid=      error x60
       upstream with resolve    app / 200
       error log: upstream timed out (110: Operation timed out) while connecting to upstream
    == nginx reloads
       (all five answer "app" again)
    == removing a prefix from list?page=2, with a variable
       proxy_pass $app/;    app / 200
       rewrite ... break;   app /list?page=2 200
    == app does not exist when nginx starts
       fixed.conf: host not found in upstream "app"
       dynamic.conf: starts
    == resolve on nginx:1.24
       invalid parameter "resolve"

Without `valid=`, a few of the 60 requests may still reach the right container:
every nginx worker keeps its own answers. Depending on the system, the error is a
502 instead of a 504.

## Clean up

The containers and the network are removed when the script ends. The images
`nginx:1.30-alpine` and `nginx:1.24` stay.

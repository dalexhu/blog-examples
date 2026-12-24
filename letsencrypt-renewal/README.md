# Renewed on disk, but the old certificate is still served

Issues certificates with certbot over HTTP-01 and DNS-01, renews one, and
compares the file on disk with what nginx really serves. The certificates come
from Pebble, the test server from Let's Encrypt, so no real domain is needed.

## Requirements

Docker, and access to the Alpine package mirror.

## Run

    ./run.sh

## Expected output

The serial numbers differ on every run.

    == HTTP-01: put a file on the web server
    Successfully received certificate.
        DNS:shop.test, DNS:www.shop.test
    == HTTP-01 for a wildcard
    Client with the currently selected authenticator does not support any combination of challenges that will satisfy the CA.
    == DNS-01 for a wildcard
    Successfully received certificate.
        DNS:*.shop.test
    == the web server uses the new certificate
       on disk 264C5221B9, served 264C5221B9
    == renew, when nothing is due
    No renewals were attempted.
    == renew for real
      /etc/letsencrypt/live/shop.test/fullchain.pem (success)
       on disk 20B9EBB2E6, served 264C5221B9
    == after nginx -s reload
       on disk 20B9EBB2E6, served 20B9EBB2E6

## Clean up

The containers, the volumes and the network are removed when the script ends. The
images `certbot/certbot:v5.12.1`, `nginx:1.29-alpine` and the two Pebble images
stay.

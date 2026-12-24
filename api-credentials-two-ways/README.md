# API credentials for programs, two ways

A tiny API that accepts two kinds of credential of its own, a bearer key and a
signed request, and OAuth 2.0 client credentials from Keycloak for comparison.

Shown by `run.sh`, with every result checked:

- issue, call, wrong scope (403), rotate with both credentials valid, revoke (401 at once)
- the table holds only a SHA-256 or a public key, and the hash does not work as a key
- a copied bearer key works on another URL and with another body; a copied signature does not, nor does sending it twice
- a disabled OAuth client gets no new token, but its last one works until it expires
- with Keycloak stopped: no new tokens, but issued tokens and the API's own keys still work

## Requirements

Docker with Compose. No port is opened on your machine.

## Run

    ./run.sh

About 40 seconds once the images are there. Another Keycloak version:
`KEYCLOAK_IMAGE=quay.io/keycloak/keycloak:<version> ./run.sh`

## Expected output

One line per call with its HTTP status, then `All results as expected.` and exit
code 0. The first unexpected result stops the run with exit code 1.

## Files

- `api/store.py`: the credential table
- `api/signing.py`: the text that gets signed
- `api/api.py`: the API and its three checks
- `api/demo.py`: the administrator and the caller

## Not for production

All passwords and secrets are fake. There is no TLS, rate limit or audit log, and
the signed text is home-made to keep it readable. For real use, look at a library
for HTTP Message Signatures (RFC 9421).

## Clean up

`run.sh` removes its containers, network and built image, also after a failure.
`docker rmi quay.io/keycloak/keycloak:26.8 python:3.12-slim` removes the base images.

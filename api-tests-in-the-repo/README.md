# API tests that live next to the code

A small order API and a [Bruno](https://www.usebruno.com/) collection for it, tagged `auth`, `read` and `write`.
The demo runs the collection, then shows how it can be green without testing anything, what a failed write
test leaves behind, and where the login token ends up.

## Requirements

Docker, and internet access to install the Bruno command line inside the container.

## Run

    ./run.sh

## Expected output

RED is expected wherever the demo breaks something on purpose.

    == the collection
       orders in the system: 1
       everything                                   green  6 requests
       orders in the system: 1
       only what reads                              green  3 requests
       the orders folder, nobody logged in          RED    5 requests
    == green or not?
       a tag with a typing mistake                  green  1 requests
       a tag with a typing mistake, no login        green  0 requests
       a wrong variable name, only status 200       green  2 requests
       the same, and the body is checked            RED    2 requests
       the filter only in params:query              RED    2 requests
    == /history answers with the order itself, because of a mistake in the API
       only status and code                         green  2 requests
       the events are checked too                   RED    2 requests
       the same, after the mistake is fixed         green  2 requests
    == a write test stops half-way
       the steps after it still run                 RED    6 requests
       orders in the system: 1
       with --bail, stopping there                  RED    6 requests
       orders in the system: 2
    == where does the token end up?
       login with setEnvVar                         green  1 requests
       lines with the token in environments/local.bru: 1
    == coverage
       6 endpoints, without a request: GET /orders/{id}/history
       with --strict: RED

## Clean up

The container is removed when it ends. The image `node:24-slim` stays.

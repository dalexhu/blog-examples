# Retrying a request without creating two orders

A small API and a client that retries. The server sometimes loses its answer or
crashes halfway. The script counts the orders for different ways of using an
idempotency key.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == the first answer is lost, the client tries again
    no protection                                 2 orders  201 {"id":2}
    a key, but a new one for each attempt         2 orders  201 {"id":2}
    the same key for each attempt                 1 order   201 {"id":1}
    a 500 after the commit, the same key          1 order   201 {"id":1}
    == the same request arrives twice at the same moment
    look for the key first, then insert           2 orders  201 {"id":1} and 201 {"id":2}
    unique key                                    1 order   201 {"id":1} and 201 {"id":1}
    unique key, but 0 rows inserted is ignored    2 orders  201 {"id":1} and 201 {"id":2}
    the first takes long, the second waits 200 ms 1 order   409 {"code":"REQUEST_IN_PROGRESS"}, later 201 {"id":1}
    == the server crashes halfway, the client tries again
    key stored first, on its own                  0 orders  200 {"message":"already done"}
    key and order in one transaction              1 order   201 {"id":1}
    == the same key for a different order
    second request                                1 order   422 {"message":"this key was used for something else"}
    == the same key from another user
    key alone is unique                           1 order   bob gets 201 {"id":1}
    user, operation and key are unique            2 orders  bob gets 201 {"id":2}
    == which answers make the client ask again?
    409, code REQUEST_IN_PROGRESS                 2 requests  201
    409, code KEY_CONFLICT                        1 request   409
    400, the message mentions the code            1 request   400
    201, the item is called like the code         1 request   201
    never an answer                               5 requests  unknown

## Clean up

The containers, the volume and the network are removed when the script ends. The
images `node:24-alpine` and `postgres:17-alpine` stay.

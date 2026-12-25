# Three locks that pass the simple test, and what an agent loop sends

Three ways to charge a payment only once are tried in three situations. The script also
runs a query with a MySQL function on PostgreSQL, and adds up the input tokens of a task
that sends its whole history at every step. The token numbers are arithmetic; no model is called.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == charges for one payment (1 is right)
                              in turn   together   slow, retried after 1.5 s
    look, then set            1         2          1
    SET NX, expires in 1 s    1         1          2
    unique row                1         1          1
    == a MySQL function in a query for PostgreSQL
    syntax error at or near "7"
    == input tokens for one task (start 5000, each step adds 2000)
     1 steps      5000
     5 steps     45000
    10 steps    140000
    20 steps    480000
    40 steps   1760000

## Clean up

The containers, the volume and the network are removed when the script ends. The
images `node:24-alpine`, `postgres:17-alpine` and `redis:7-alpine` stay.

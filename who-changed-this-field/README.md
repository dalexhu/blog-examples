# A history of changed fields

Compares a history written by the application with one written by a trigger in
PostgreSQL, and shows how the trigger learns who made a change.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == who notices which change? (number of history rows)
    saved in the application                application: 1    trigger: 1
    UPDATE for all three customers          application: 0    trigger: 3
    saved without a change                  application: 0    trigger: 0
    200 becomes 200.00                      application: 0    trigger: 0
    Cid becomes NULL                        application: 0    trigger: 1
    a field that is not on the list         application: 0    trigger: 0
    rolled back                             application: 0    trigger: 0
    == who does the trigger think it was?
    an UPDATE by hand                       database user postgres
    the application, but it forgot to say   database user postgres
    set for the transaction                 ann
      the next request, same connection     database user postgres
    set for the session                     ann
      the next request, same connection     ann
    == a key made of two columns, joined with a comma
    A,1 + 2 and A + 1,2                     the same key
    the same as JSON                        different
    what the trigger stores                 {"code": "A,1", "line": "2"}
    == what was the credit before the last three changes?
    credit | 400 | 500
    credit | 500 | 450
    credit | 450 | 700
    first old value: 400
    == cost: updating 100,000 rows
    WAL without history                     19 MB
    WAL with history                        41 MB

## Clean up

The container and its volume are removed when the script ends. The image
`postgres:17-alpine` stays.

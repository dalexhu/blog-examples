# Two imports of the same transaction

An import looks up which transactions are missing and then writes them. Uploading
the same file twice works. The script holds two imports between the lookup and the
write, lets them go, and counts the rows: without a constraint, with one, and with
`ON CONFLICT DO NOTHING`.

## Requirements

Docker, and bash on your computer.

## Run

    ./run.sh

## Expected output

    == the test the author ran: file B twice, one after the other
      rows added                                10, then 0
      transaction 42 is in the ledger           1 x
      the other nine that were saved            9
    == files A and B at the same time, no constraint
      transaction 42 is in the ledger           2 x
      the other nine that were saved            9
    == a unique constraint, B arrives second
      B is told                                 duplicate key value
      transaction 42 is in the ledger           1 x
      the other nine that were saved            0
    == a unique constraint and ON CONFLICT DO NOTHING
      transaction 42 is in the ledger           1 x
      the other nine that were saved            9
    == the same, but B says transaction 42 is 900, not 100
      B is told                                 9 rows added
      amount of transaction 42                  100

## Clean up

The container and its volume are removed when the script ends. The image
`postgres:17-alpine` stays.

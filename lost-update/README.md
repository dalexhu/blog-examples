# Two people change the same row

Two sessions read a row, wait a second, and write it. The script compares plain
reads, transactions, locks and a single statement, and then shows what a version
number does for an edit form, and three ways in which it does nothing.

## Requirements

Docker, and bash on your computer.

## Run

    ./run.sh

## Expected output

    == 10 in stock, two people sell one each at the same time (8 is right)
    read, then write                            9
    the same in a transaction                   9
    the same, SERIALIZABLE                      9, one gets: ERROR 1213 (40001) at line 1: Deadlock found when trying to get lock
    read with FOR UPDATE                        8
    stock = stock - 1                           8
    PostgreSQL, READ COMMITTED                  9
    PostgreSQL, REPEATABLE READ                 9, one gets: ERROR:  could not serialize access due to concurrent update
    == a form: Ann and Bob both open version 1, Ann saves first
    Ann saves with version 1, rows changed:     1
    Bob saves with version 1, rows changed:     0
    the note is                                 Ann
    == the server ignores the version from the form and reads it again
    Bob saves, rows changed:                    1
    the note is                                 Bob
    == updated_at instead of a version, whole seconds
    Ann saves in the same second, rows changed: 1
    Bob saves in the same second, rows changed: 1
    == 0 rows changed does not always mean a conflict
    write the same note again, rows changed:    0

## Clean up

The containers and their volumes are removed when the script ends. The images
`mysql:8.4` and `postgres:17-alpine` stay.

# The same SQL in MySQL and PostgreSQL

Runs the same statements in both databases and puts the results next to each other.

## Requirements

Docker, about 1 GB of free memory, and bash on your computer.

## Run

    ./run.sh

## Expected output

                                              MySQL                             PostgreSQL
    == different answers, no error
    name = 'ann'                              1,2                               2
    name LIKE 'a%'                            1,2                               2
    name = 'jose'                             4                                 (nothing)
    5 / 2                                     2.5000                            2
    ORDER BY discount                         2,4,1,3                           4,1,3,2
    ORDER BY discount DESC LIMIT 1            3                                 2
    CONCAT('a', NULL)                         NULL                              a
    GREATEST(1, NULL)                         NULL                              1
    'a' || 'b'                                0                                 ab
    LENGTH('José')                           5                                 4
    == an error in PostgreSQL
    code = 5                                  1,2,3                             ERROR:  operator does not exist: character varying = integer
    1 / 0                                     NULL                              ERROR:  division by zero
    '2026-02-30' into a DATE                  ERROR: Incorrect date value: '20  ERROR:  date/time field value out of range: "2026-02-30"
    == a unique email
    'Ann@example.com', then 'ann@example.com' ERROR: Duplicate entry 'ann@exam  2
    the unique index afterwards, rows         1                                 2
    == one statement fails, the next ones go on, then COMMIT
    rows saved                                2                                 0
    == the same query twice in one transaction, somebody changes the row in between
    n, first and second time                  10,10                             10,3
    == rows copied with their ids, then a new one
    insert without an id                      3                                 ERROR:  duplicate key value violates unique constraint "orders_pkey"
    after setval()                                                              3
    == setval() when the table is not simply full of copied rows
    simple: empty table                                                         next id 1
    simple: rows 1 and 2 copied                                                 next id 3
    simple: 100 used, rows 1 and 2 left                                         next id 3
    careful: empty table                                                        next id 1
    careful: rows 1 and 2 copied                                                next id 3
    careful: 100 used, rows 1 and 2 left                                        next id 101
    == PostgreSQL told to ignore case
    name = 'ann'                                                                Ann
    insert 'ANN'                                                                ERROR:  duplicate key value violates unique constraint "people_name_ke
    name LIKE 'a%'                                                              ERROR:  nondeterministic collations are not supported for LIKE

## Clean up

The containers and their data are removed when the script ends. The images `mysql:8.4`
and `postgres:17-alpine` stay.

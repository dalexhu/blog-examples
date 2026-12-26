# One row per parameter

Stores the same 50,000 devices with one row per parameter, one column per parameter and
one JSON column, and counts the reads of each query (the sum of the `Handler_read_*`
counters, temporary tables included). It also compares the
devices that the queries find, id by id, and stops if they differ.

## Requirements

Docker, about 1.5 GB of free memory, and bash on your computer.

## Run

    ./run.sh

## Expected output

    == 50,000 devices with 10 parameters: size
    params                                            52 MB
    devices_wide                                      15 MB
    devices_json                                      21 MB
    == rows read to show one page of 20 devices
    one row per parameter, view over everything       550,040
    one row per parameter, find the 20 first          525
    one column per parameter                          42
    == status = fault and temperature above 95: what is found
    one row per parameter, view over everything       20 devices
    one row per parameter, joined, index on value     20 devices
    one column per parameter, index                   20 devices
    JSON, index on two expressions                    20 devices
       the same ones all four times; rows read for it
    one row per parameter, view over everything       500,044
    one row per parameter, joined, index on value     1,022
    one column per parameter, index                   42
    JSON, index on two expressions                    42
    == status = fault and temperature above 99: what is found
    one row per parameter, view over everything       0 devices
    one row per parameter, joined, index on value     0 devices
    one column per parameter, index                   0 devices
    JSON, index on two expressions                    0 devices
       the same ones all four times; rows read for it
    one row per parameter, view over everything       500,004
    one row per parameter, joined, index on value     1,002
    one column per parameter, index                   2
    JSON, index on two expressions                    2
    == everything is text
    highest temperature, as text                      9.5
    highest temperature, as a number                  100.1
    == what the database accepts
    code 'TEMPRATURE' (a typing error)                saved
    temperature 'about 20'                            saved
    the same in a DECIMAL column                      ERROR 1366 (HY000): Incorrect decimal value: 'about 20' for column 'temp
    code 'TEMPRATURE' with a table of codes           ERROR 1452 (23000): Cannot add or update a child row: a foreign key cons
    == the same parameter saved twice (no unique key), 21 and then 9
    the page shows                                    9
    == a new parameter for all devices
    one row per parameter: rows to insert             50000
    one column: ADD COLUMN, ALGORITHM=INSTANT         done, nothing copied

## Clean up

The container and its data are removed when the script ends. The image `mysql:8.4` stays.

# Four kinds of PostgreSQL index and what they can do

Creates a table with 500,000 rows and counts the pages that each query reads with a
B-tree, GIN, BRIN and GiST index. It also measures how much WAL new rows create.

## Requirements

Docker, and about 1 GB of free disk space.

## Run

    ./run.sh

## Expected output

    == without an index
    logs                                     10816 pages
    one day                                 no index          10816 pages
    == a B-tree on every column
    one day                                 at_btree             39 pages
    a tag in the array                      no index          10816 pages
    two fields in the JSON                  no index          10816 pages
    text starts with                        message_btree         3 pages
    text contains                           no index          10816 pages
    == GIN
    a tag in the array                      tags_gin            511 pages
    two fields in the JSON                  data_gin            285 pages
    text contains                           message_gin          17 pages
    text contains, two letters              no index          10816 pages
    data->>'status' = '404'                 no index          10816 pages
    tags_gin                                   541 pages
    data_gin                                   690 pages
    data_gin_path                              554 pages
    message_gin                               6491 pages
    == BRIN
    at_btree                                  1374 pages
    at_brin                                      3 pages
    one day                                 at_brin             133 pages
    one account, values in random order     account_brin      10824 pages
    one day, after updating 1% of the rows  at_brin             274 pages
    == what 20,000 new rows cost, in MB of WAL
    no index                                   3.9
    B-tree on the time                         5.1
    BRIN on the time                           4.0
    GIN on the tags                           59.3
    GIN on the text                           44.1
    == GiST: bookings of rooms
    who overlaps with this half hour        no index           1472 pages
    the same, with a B-tree                 no index           1472 pages
    the same, with GiST                     during_gist          42 pages
    booking room 1 twice at the same time   refused

## Clean up

The container and its volume are removed when the script ends. The image
`postgres:17-alpine` stays.

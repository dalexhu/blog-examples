# Four kinds of PostgreSQL index and what they can do

Creates a table with 500,000 rows and counts the 8 kB blocks that each query accesses with a
B-tree, GIN, BRIN and GiST index. It also measures how much WAL new rows create.

## Requirements

Docker, and about 1 GB of free disk space.

## Run

    ./run.sh

## Expected output

    == without an index
    logs                                     10816 pages in size
    one day                                 no index          10816 block accesses
    == a B-tree on every column
    one day                                 at_btree             39 block accesses
    a tag in the array                      no index          10816 block accesses
    two fields in the JSON                  no index          10816 block accesses
    text starts with                        message_btree         3 block accesses
    text contains                           no index          10816 block accesses
    == GIN
    a tag in the array                      tags_gin            511 block accesses
    two fields in the JSON                  data_gin            285 block accesses
    text contains                           message_gin          17 block accesses
    text contains, two letters              no index          10816 block accesses
    data->>'status' = '404'                 no index          10816 block accesses
    tags_gin                                   541 pages in size
    data_gin                                   690 pages in size
    data_gin_path                              554 pages in size
    message_gin                               6491 pages in size
    == BRIN
    at_btree                                  1374 pages in size
    at_brin                                      3 pages in size
    one day                                 at_brin             133 block accesses
    one account, values in random order     account_brin      10824 block accesses
    one day, after updating 1% of the rows  at_brin             274 block accesses
    == what 20,000 new rows cost, in MB of WAL
    no index                                   3.9
    B-tree on the time                         5.1
    BRIN on the time                           4.0
    GIN on the tags                           59.3
    GIN on the text                           44.1
    == GiST: bookings of rooms
    who overlaps with this half hour        no index           1472 block accesses
    the same, with a B-tree                 no index           1472 block accesses
    the same, with GiST                     during_gist          42 block accesses
    booking room 1 twice at the same time   refused

## Clean up

The container and its volume are removed when the script ends. The image
`postgres:17-alpine` stays.

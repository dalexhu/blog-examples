# When MySQL can use an index and when it cannot

A table with 100,000 orders. For each query, the script shows how many rows the
server read, taken from the `Handler_read` counters. It then shows what a number
finds in a text column, and how an update without an index blocks others.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == rows read to answer the query
    order_no = '500007'                                       2
    order_no = 500007                                         every row (100000)
    customer = '7'                                            21
    DATE(created_at) = '2026-03-01'                           every row (100000)
    created_at >= '2026-03-01' AND created_at < '2026-03-02'  289
    order_no LIKE '50000%'                                    10
    order_no LIKE '%0007'                                     every row (100000)
    customer + 0 = 7                                          every row (100000)
    status = 'open' AND customer = 100                        21
    status = 'closed'                                         every row (100000)
    customer = 7 OR note = 'y'                                every row (100000)
    join, utf8mb4 to utf8mb4                                  6
    join, utf8mb4 to utf8mb3                                  every row (100000)
    the same, the other side converted by hand                6
    join, two collations                                      ERROR 1267 Illegal mix of collations
    DATE(created_at) with an index on DATE(created_at)        289
    == EXPLAIN, then SHOW WARNINGS
    Cannot use ref access on index 'order_no' due to type or collation conversion on field 'order_no'
    == a number compared with a text column finds other rows
    v = '42'  finds  '42'
    v = 42    finds  '42','042','42abc',' 42'
    v = 9007199254740992 finds '9007199254740993'
    UPDATE ... WHERE v = 42 on this table:                    ERROR 1292 (22007) at line 1: Truncated incorrect DOUBLE value: '42abc'
    == an update in an open transaction, then somebody updates another order
    WHERE order_no = '500007', the other update:              works
    WHERE order_no = 500007, the other update:                ERROR 1205 (HY000) at line 1: Lock wait timeout exceeded

## Clean up

The container and its volume are removed when the script ends. The image `mysql:8.4`
stays.

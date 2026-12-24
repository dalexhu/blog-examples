# sysbench insists on SSL although it is off

The same sysbench 1.0.20 with two versions of the MariaDB client library, against
a MySQL server without TLS. Since 3.4 the library verifies the certificate by
default, and `--mysql-ssl=off` never reaches it.

## Requirements

Docker, and access to the Alpine package mirror.

## Run

    ./run.sh

## Expected output

    == sysbench 1.0.20, mariadb-connector-c-3.3.10
       no option                                     Inserting 5 records into 'sbtest1'
       --mysql-ssl=off                               Inserting 5 records into 'sbtest1'
       MARIADB_TLS_DISABLE_PEER_VERIFICATION=1       Inserting 5 records into 'sbtest1'
    == sysbench 1.0.20, mariadb-connector-c-3.4.9
       no option                                     error 2026: TLS/SSL error: SSL is required, but the server does not support it
       --mysql-ssl=off                               error 2026: TLS/SSL error: SSL is required, but the server does not support it
       MARIADB_TLS_DISABLE_PEER_VERIFICATION=1       Inserting 5 records into 'sbtest1'

## Clean up

The containers and the network are removed when the script ends. The images
`mysql:8.4`, `alpine:3.22` and `alpine:3.25` stay.

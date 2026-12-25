# VARCHAR(50) or VARCHAR(255)

Compares the size on disk, the memory for grouping and sorting, and what happens when
the column is made longer. The memory figures can differ a little between versions.

## Requirements

Docker with about 3 GB of memory, and bash on your computer. The data is kept in memory.

## Run

    ./run.sh

## Expected output

    == 200,000 rows with the same 41 characters: size on disk
    varchar(50)                                 21 MB
    varchar(255)                                21 MB
    varchar(5000)                               21 MB
    char(255)                                   68 MB
    == memory for a query
    GROUP BY, TempTable, c50                    95.3 MB
    GROUP BY, TempTable, c255                   95.3 MB
    GROUP BY, TempTable, c5000                  95.3 MB
    GROUP BY, MEMORY, c50                       88.2 MB
    GROUP BY, MEMORY, c255                      403.5 MB
    GROUP BY, MEMORY, c5000                     1024.7 MB
    ORDER BY, c50                               59.6 MB
    ORDER BY, c255                              59.6 MB
    ORDER BY, c5000                             59.7 MB
    == making it longer without blocking anybody (ALGORITHM=INPLACE, LOCK=NONE)
    utf8mb4: 50 to 63                           works
    utf8mb4: 50 to 64                           ERROR 1846 (0A000): ALGORITHM=INPLACE is not supported. Reason: Cannot change column type INPLACE. Try ALGORITHM=COPY.
    utf8mb4: 50 to 255                          ERROR 1846 (0A000): ALGORITHM=INPLACE is not supported. Reason: Cannot change column type INPLACE. Try ALGORITHM=COPY.
    utf8mb4: 64 to 255                          works
    latin1: 50 to 255                           works
    latin1: 255 to 256                          ERROR 1846 (0A000): ALGORITHM=INPLACE is not supported. Reason: Cannot change column type INPLACE. Try ALGORITHM=COPY.
    utf8mb4: 100 to 50                          ERROR 1846 (0A000): ALGORITHM=INPLACE is not supported. Reason: Cannot change column type INPLACE. Try ALGORITHM=COPY.
    == the same change without saying how: rows that were copied
    c50, from 50 to 63                          0
    c50, from 63 to 255                         200000
    copying while others write                  ERROR 1846 (0A000): LOCK=NONE is not supported. Reason: COPY algorithm requires a lock. Try LOCK=SHARED.
    == MODIFY without repeating NOT NULL and DEFAULT
    the column is now                           varchar(60), nullable: YES, default: NULL
    == the number counts characters, not bytes
    5 Chinese characters                        5 characters, 15 bytes
    6 letters                                   ERROR 1406 (22001): Data too long for column 'name' at row 1
    == limits
    one VARCHAR(16383)                          works
    VARCHAR(16383) and an INT                   ERROR 1118 (42000): Row size too large. The maximum row size for the used table type, not counting BLOBs, is 65535. This includes storage overhead, ch
    index on VARCHAR(768)                       works
    index on VARCHAR(769)                       ERROR 1071 (42000): Specified key was too long; max key length is 3072 bytes

## Clean up

The container is removed when the script ends. The image `mysql:8.4` stays.

# When @Transactional is silently ignored

Twelve ways to call a transactional method. Every case saves two rows and then
fails, so rows that are left were not rolled back. The two log cases check whether
a separate `REQUIRES_NEW` transaction survives.

## Requirements

Docker, and access to Maven Central.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    bean class: Orders$$...
       called from outside                    0 row(s) left   IllegalStateException
       this.saveAll()                         2 row(s) left   IllegalStateException
       annotation on the outer method         0 row(s) left   IllegalStateException
       another bean calls it                  0 row(s) left   IllegalStateException
       injected self                          0 row(s) left   IllegalStateException
       TransactionTemplate                    0 row(s) left   IllegalStateException
       checked exception                      2 row(s) left   IOException
       checked exception, rollbackFor         0 row(s) left   IOException
       exception caught inside                2 row(s) left   no exception
       final method                           0 row(s) left   NullPointerException
       log row via this, REQUIRES_NEW         0 row(s) left   IllegalStateException
       log row via other bean, REQUIRES_NEW   1 row(s) left   IllegalStateException

## Clean up

The containers and the network are removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.

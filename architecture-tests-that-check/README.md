# What an architecture test notices, and what it misses

One ArchUnit rule, "shipping does not use the table of orders", is tried on code that breaks it
in four ways, then written with a typing mistake, and then frozen on code that is already wrong.

`Check.java` holds the rule and the runs. The classes in `shop/shipping` each break it in one way.

## Requirements

Docker, and internet access for Maven to download the libraries.

## Run

    ./run.sh

## Expected output

    == four ways around the rule
       nothing wrong                                passes
       uses the class                               FAILS: 2 violation(s)
       uses a constant of the class                 passes
       names the table in SQL                       passes
       loads the class by name                      passes
    == a typing mistake in the rule, on code that breaks it
       written correctly                            FAILS: 2 violation(s)
       mistake in the part being checked            FAILS: the rule matched no classes
       mistake in what is forbidden                 passes
    == freezing what is already wrong
       first run, one old violation                 passes
       a second class does the same                 FAILS: 2 violation(s)
       the old one is fixed                         passes
       the old one comes back                       FAILS: 2 violation(s)

## Clean up

The container is removed when it ends. The image `maven:3.9-eclipse-temurin-21` stays.

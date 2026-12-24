# Design patterns in Java 21

Small programs for a series of posts, one folder for each.

- [today](today/): Strategy as a table of lambdas, Visitor as a sealed type, a
  singleton that turns into two, and decorators in two different orders
- [branches](branches/): a table of allowed states, two requests that ship the
  same order, and two traps of Template Method
- [layers](layers/): decorators in the right and the wrong order, and what a
  dynamic proxy doesn't see

## Requirements

Docker.

## Run

    ./today/run.sh
    ./branches/run.sh
    ./layers/run.sh

## Expected output

`today`:

    strategy:  express, 2 kg = 2000
    decorator: count around retry = 1, retry around count = 3
    singleton: class still the same after a copy? false, enum? true
    observer:  first listener failed, the second one saw []
    visitor:   card ending in 1234
    == add a kind of payment and compile again
    Shapes.java:10: error: the switch expression does not cover all possible input values
    1 error

`branches` (long lines are cut here):

    == strategy
    express, 2 kg:              2000
    typo in a map:              NullPointerException: Cannot invoke "java.util.function.IntUnaryOperator.applyAsIn
    typo with an enum:          IllegalArgumentException: No enum constant Branches.Shipping.EXPRES
    == state
    moves possible / allowed:   12 / 4
    ship a cancelled order:     IllegalStateException: CANCELLED -> SHIPPED is not allowed
    two requests, plain set:    2 parcels
    two requests, compare+set:  1 parcel
    == template method
    hook called by constructor: NullPointerException: Cannot invoke "java.util.List.add(Object)" because "this.log
    check() without super:      empty rows saved: 1
    steps passed as functions:  IllegalArgumentException: empty row

`layers`:

    == inheritance
    3 elements added, counted:  6
    == decorators, in two orders
    check around cache, guest:  SecurityException: not allowed
    cache around check, guest:  content of a
    == dynamic proxy
    readAll() calls read() twice, counted: 1
    cast to the real class:     ClassCastException
    exception, unwrapped:       IOException: disk error
    exception, not unwrapped:   UndeclaredThrowableException

## Clean up

The container is removed when the script ends. The image
`eclipse-temurin:21-jdk` stays.

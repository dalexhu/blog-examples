# Design patterns in Java 21

Small programs for a series of posts, one folder for each.

- [today](today/): Strategy as a table of lambdas, Visitor as a sealed type, a
  singleton that turns into two, and decorators in two different orders
- [branches](branches/): a table of allowed states, two requests that ship the
  same order, and two traps of Template Method
- [layers](layers/): decorators in the right and the wrong order, and what a
  dynamic proxy doesn't see
- [creating](creating/): a builder that shares its list, Lombok's lost default
  value, and a factory that hands out one object to everybody
- [only-one](only-one/): a singleton that turns into two, one that never recovers
  from a failed start, and tests that depend on their order
- [boundaries](boundaries/): a supplier's -999 in an average, a fake that behaves
  differently from the real thing, and a link that is cut off
- [requests](requests/): a claim that nobody approves, a command that is
  delivered twice, and an undo that doesn't

## Requirements

Docker.

## Run

    ./today/run.sh
    ./branches/run.sh
    ./layers/run.sh
    ./creating/run.sh
    ./only-one/run.sh
    ./boundaries/run.sh
    ./requests/run.sh

`creating` downloads Lombok from Maven Central.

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

`creating`:

    == builder
    swapped arguments compile: Transfer[from=shop-9, to=customer-1, amount=10]
    forgot to():               NullPointerException: to
    list shared:               first mail goes to [ann, bob]
    list copied:               first mail goes to [ann]
    Lombok, retries = 3:       0
    with @Builder.Default:     3
    == factory
    map of objects, 2nd export:   ann;bob;
    map of suppliers, 2nd export: bob;
    == prototype
    original after editing the clone: Invoice, [logo, second notice]
    == what the compiler said about Lombok
    warning: @Builder will ignore the initializing expression entirely. If you want the initializing expression to

`only-one`:

    == how many are there?
    first use by two threads, no lock: 2
    holder class, two threads:         1
    enum, loaded by two applications:  2
    == the first start fails
    database down:     ExceptionInInitializerError
    database up again: NoClassDefFoundError
    == a field in a shared object
    one user sees the page of another user
    == tests that depend on their order
    price test first:  pass
    price test second: FAIL, got 10 EUR
    == pass it in instead
    weekend on a fixed Saturday: true

`boundaries`:

    == adapter
    average of the raw values: -293.7
    through the adapter:       15.0 C
    vendor down, hidden:       no measurements
    vendor down, reported:     WeatherUnavailable: station south, vendor status 17
    contract, adapter: keeps the contract
    contract, fake:    breaks it: [unknown station must fail]
    == facade: the card is declined
    steps done by the caller: 9 of 10 left
    through the facade:       10 of 10 left
    == bridge: one message, two channels
    ignores the limit,  mail: Your appointment is tomorrow at nine. Cancel here: https://example.com/c/8431
    ignores the limit,  sms: Your appointment is tomorrow at nine. Cancel here: https://e
    asks for the limit, mail: Your appointment is tomorrow at nine. Cancel here: https://example.com/c/8431
    asks for the limit, sms: Tomorrow 9:00. Cancel: https://example.com/c/8431

`requests`:

    == chain: who approves it?
    999 -> team lead
    1000 -> null
    1001 -> manager
    with an end:  IllegalStateException: nobody is responsible for 1000
    == chain: the order of filters
    login, then log: [ann 200]
    log, then login: [ann 200, mallory 401]
    a filter that drops the answer: null
    == command: stored now, run later
    reads the object: 130
    holds the value:  100
    == command: delivered twice
    without an id: 100, with an id: 50
    == undo a price rise of 10 %
    take 10 % off again: 99
    put the old one back: 100
    == memento
    saved a reference: after undo [circle, square]
    saved a copy:      after undo [circle]
    undo -> ab, redo -> abc, undo and type X, redo -> abX

## Clean up

The containers are removed when the scripts end. The images
`eclipse-temurin:21-jdk` and `maven:3.9-eclipse-temurin-21` stay.

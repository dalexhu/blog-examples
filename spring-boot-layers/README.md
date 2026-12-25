# Layers in a Spring Boot backend

A tiny shop with controllers, two kinds of service (basic and composite), one mapper per
table and one read-only mapper for a report. `shop/shortcuts` holds one class for each arrow
that should not exist. `Rules.java` turns the arrows into ArchUnit rules.

It shows that:

- writing a table past its service skips the rule that lives there
- two service calls from a controller are two transactions; one composite service makes them one
- a list built by asking a service for each row runs 101 queries for 100 rows; a batch needs
  2 and a join 1
- Spring Boot does not start when two services need each other
- every forbidden arrow can be caught by a test
- the rule behind the door has to be complete: an order for -3 would add 3 to the stock

The program checks every result itself and stops with an error if one is different.

The rules live in the main code here so that they can be printed. In a project they belong in
`src/test`.

## Requirements

Docker, and access to Maven Central.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    == 5 in stock, somebody takes 8
       through StockService:   refused (not enough stock), stock 5
       straight to the mapper: accepted, stock -3
    == 50 in stock, odd quantities
       order  -3: refused (at least 1), stock 50
       order   0: refused (at least 1), stock 50
       order  11: refused (at most 10 per order), stock 50
       order 1 and 10: accepted, stock 39
    == 50 in stock, an order for 20 is refused after the stock was taken
       the controller calls two services: orders 0, stock 30
       one composite service:             orders 0, stock 50
    == a list of 100 orders with customer names
       ask CustomerService for each: 101 queries, 100 rows
       ask CustomerService once    : 2 queries, 100 rows
       read-only mapper with a join: 1 queries, 100 rows
       the same lines all three ways, also for 0 orders and for 2 orders of one customer
    == two basic services that need each other
       does not start: BeanCurrentlyInCreationException
    == the arrows as rules: violations in the shop, violations in shortcuts/
       controller -> mapper           0   1
       composite -> table mapper      0   3
       basic -> composite             0   1
       basic -> other table's mapper  0   1
       read mapper writes             0   1
       basic -> basic (avoid)         0   1
    everything as expected

The two numbers after each rule count single references, so one class can add more than one.

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.

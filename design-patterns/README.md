# Design patterns in Java 21

Small programs for a series of posts, one folder for each.

- [today](today/): Strategy as a table of lambdas, Visitor as a sealed type, a
  singleton that turns into two, and decorators in two different orders

## Requirements

Docker.

## Run

    ./today/run.sh

## Expected output

    strategy:  express, 2 kg = 2000
    decorator: count around retry = 1, retry around count = 3
    singleton: class still the same after a copy? false, enum? true
    observer:  first listener failed, the second one saw []
    visitor:   card ending in 1234
    == add a kind of payment and compile again
    Shapes.java:10: error: the switch expression does not cover all possible input values
    1 error

## Clean up

The container is removed when the script ends. The image
`eclipse-temurin:21-jdk` stays.

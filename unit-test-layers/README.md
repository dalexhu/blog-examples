# Which layer of unit tests notices which mistake?

A small billing program in three layers: a rule (`Discount`), a calculation (`StandardPricing`) and
the coordination (`Billing`). `demo.sh` puts five mistakes into a copy of the code, one at a time,
and prints which test class fails. Then it shows how an exclude in Surefire lets a nested class in.

It takes about 20 seconds after the first download.

## Requirements

Docker, and internet access for Maven to download the libraries.

## Run

    ./run.sh

## Expected output

    == no mistakes
       everything is green
    == a limit is off by one
       noticed by DiscountTest
    == the rate is applied twice
       noticed by BillingTogetherTest
       noticed by StandardPricingTest
    == the first pricing is always used
       noticed by BillingTest
       noticed by BillingTogetherTest
    == one bad order stops all the others
       noticed by BillingTest
       noticed by BillingTogetherTest
    == no rate returns -1 instead of throwing, and its own test is updated
       noticed by BillingTogetherTest
    == which classes does mvn test run?
       surefire as it comes          : DatabaseIT stays out
       with an exclude for *IT.java  : part of DatabaseIT runs
       and one for nested classes too: DatabaseIT stays out

## Clean up

The container is removed when it ends. The image `maven:3.9-eclipse-temurin-21` stays.

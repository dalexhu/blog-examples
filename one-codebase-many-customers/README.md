# One codebase, many customers

One jar, two made-up customers. The jar is built once; an environment variable
says for whom it runs. Each kind of difference has its own place:

| Difference | Where |
|---|---|
| A value | `src/main/resources/customer/<code>.yml` |
| Has a feature or not | `features` in the same file; the menu is filtered by it |
| A different rule | a class marked `@ForCustomer`, see `CopyRule.java` |
| Different starting data | `db/migration/customer/<code>/`, data only |
| A different look | `customer/<code>/templates/`, otherwise the common file |

It shows that:

- the same jar behaves differently for the two customers
- without a customer, or with an unknown one, it does not start
- with the database of another customer it stops before the first migration
- a test fails when business code asks for a customer by name, and when a profile
  leaves out a feature

## Requirements

Docker, and internet access to download the libraries. No port is opened.

## Run

    ./run.sh

It takes about 30 seconds once the image is there.

## Expected output

    == the same jar for acme
       template   Daily report for Acme Works
       sections   [weather, crew, work]
       menu       [Reports, Weekly summary, Work plan]
       copied     [weather, crew, work]
    == the same jar for globex
       template   GLOBEX / SITE DIARY
       sections   [weather, work, safety]
       menu       [Reports, Photos, Permits]
       copied     [weather, work]
    == no customer given
       does not start: ...
    == a customer that does not exist
       does not start: ...
    == globex with the database of acme
       does not start: this database belongs to acme, the program runs for globex
    == somebody writes if (customer is acme)
       test: customer name in business code: ...
    == a new feature is missing in one profile
       test: profiles list different features

The database is H2, in a file per customer. Hiding a menu entry is not access
control: in a real program the endpoint has to check the feature too.

## Clean up

The container and the download cache are removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.

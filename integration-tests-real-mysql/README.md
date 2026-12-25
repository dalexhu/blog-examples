# Integration tests on a real MySQL

A job sends one reminder for every order that is unpaid after three days. The unit test uses a fake
database. The integration test runs the scenarios in `src/test/resources/scenarios` against a real MySQL
that exists only for this run. The demo puts one mistake into the code at a time and shows which test notices.

## Requirements

Docker, and internet access for the Maven dependencies.

## Run

    ./run.sh

## Expected output

It takes about a minute. How often the runs in one shared database fail differs from time to time.

    == one mistake at a time
       no mistake                                     unit: green  real MySQL: green
       scenarios: {active=3, characterization=1, pending=1}
       a limit is off by one: < instead of <=         unit: green  real MySQL: RED
          01-three-days.yml: unpaid for exactly three days, one reminder
       the check for an earlier reminder is gone      unit: green  real MySQL: RED
          02-runs-again.yml: the job runs again, nobody is reminded twice
       cancelled orders are not left out              unit: green  real MySQL: RED
          03-cancelled.yml: a cancelled order gets no reminder
       a typing mistake in a column name              unit: green  real MySQL: RED
          Unknown column 'o.create_at'
    == green, although nothing was checked
       empty folder, with a guard:       RED
       all of them pending, with a guard: RED
       a status with a typing mistake:   RED
       empty folder, no guard:           green
       all of them pending, no guard:    green
       a key written twice, with a guard: RED
       a key written twice, no guard:     green
    == two runs at the same time, on one MySQL server
       a database for each run: 0 of 3 attempts failed
       one shared database    : 2 of 3 attempts failed

## Clean up

The containers and the network are removed at the end. The images `mysql:8.4` and
`maven:3.9-eclipse-temurin-21` stay.

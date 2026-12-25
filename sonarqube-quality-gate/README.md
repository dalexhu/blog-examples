# A SonarQube quality gate for a frontend and a backend

Starts an empty SonarQube and scans two small projects. The frontend changes step by step, and the demo prints
what the quality gate says each time. The backend has two Maven modules, and shows what happens to coverage
without a report for all modules.

## Requirements

Docker with about 4 GB of memory, and internet access.

## Run

    ./run.sh

## Expected output

It takes about a minute and a half once the images are there. The lines starting with `web` and `api` may be mixed,
because both scans run at the same time.

    web: the first scan, not one test                     ok
    web: 6 new lines without a test                       ok
    web: 40 more without a test                           FAILED
            new_coverage is 0, the limit is 80
    web: the same, without waiting for the gate           ok
            new_coverage is 0, the limit is 80
    web: tested, but the path of the report is wrong      FAILED
            new_coverage is 0, the limit is 80
            log: No coverage information will be saved because all LCOV files cannot be found.
    web: tested, and the report is found                  ok
    web: one line that compares a with a                  FAILED
            new_violations is 1, the limit is 0
    api: one report per module, as JaCoCo does it
            coverage of core: 0.0 %
            coverage of app: 100.0 %
            lines to cover: 6
    api: one report for all modules
            coverage of core: 100.0 %
            coverage of app: 100.0 %
            lines to cover: 5
    api: the same, and the test files are left out of the scan
            coverage of core: 100.0 %
            coverage of app: 100.0 %
            lines to cover: 5

## Clean up

The containers and the network are removed at the end, and so is everything in SonarQube. The images
`sonarqube:26.12.0.136340-community`, `node:24-slim` and `maven:3.9-eclipse-temurin-21` stay.

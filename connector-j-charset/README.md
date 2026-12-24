# Characters that no longer save after a MySQL driver upgrade

Writes the same five characters to a `latin1` table with Connector/J 5.1.49 and
8.4.0. The old driver stores question marks without an error, the new one reports
the characters that do not fit.

## Requirements

Docker, and access to Maven Central.

## Run

    ./run.sh

## Expected output

    == driver 5.1.49, latin1 table
       connection charset: latin1
       é                    ok
       em dash              ok
       non-breaking hyphen  saved as ?  <- lost, no error
       中                    saved as ?  <- lost, no error
       emoji                saved as ??  <- lost, no error
    == driver 8.4.0, latin1 table
       connection charset: utf8mb4
       é                    ok
       em dash              ok
       non-breaking hyphen  error: Incorrect string value: '\xE2\x80\x91'
       中                    error: Incorrect string value: '\xE4\xB8\xAD'
       emoji                error: Incorrect string value: '\xF0\x9F\x98\x80'
    == driver 8.4.0, latin1 table, characterEncoding=Cp1252
       connection charset: latin1
       é                    ok
       em dash              ok
       non-breaking hyphen  saved as ?  <- lost, no error
       中                    saved as ?  <- lost, no error
       emoji                saved as ?  <- lost, no error
    == driver 8.4.0, latin1 table, characterEncoding=latin1
       connection charset: latin1
       é                    ok
       em dash              saved as ?  <- lost, no error
       non-breaking hyphen  saved as ?  <- lost, no error
       中                    saved as ?  <- lost, no error
       emoji                saved as ?  <- lost, no error
    == driver 8.4.0, utf8mb4 table
       connection charset: utf8mb4
       é                    ok
       em dash              ok
       non-breaking hyphen  ok
       中                    ok
       emoji                ok

## Clean up

The containers and the network are removed when the script ends. The images `mysql:8.4` and
`eclipse-temurin:21-jdk` stay.

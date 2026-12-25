# A date-only string in three time zones

Reads `"2026-03-15"` and sends a picked date as JSON, in Edmonton, UTC and
Shanghai. Each side of UTC loses a day in one direction.

It also compares two ways to read a date as local time, using a date that does not exist.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == America/Edmonton
       new Date("2026-03-15"), shown locally        2026-03-14   <- wrong day
       new Date(y, m - 1, d), shown locally         2026-03-15
       new Date(s + "T00:00:00"), shown locally     2026-03-15
       picked date, sent as JSON                    2026-03-15
       picked date, sent as a local date string     2026-03-15
       "2026-13-45", split into numbers             2027-02-14
       "2026-13-45", with T00:00:00 added           Invalid Date
    == UTC
       new Date("2026-03-15"), shown locally        2026-03-15
       new Date(y, m - 1, d), shown locally         2026-03-15
       new Date(s + "T00:00:00"), shown locally     2026-03-15
       picked date, sent as JSON                    2026-03-15
       picked date, sent as a local date string     2026-03-15
       "2026-13-45", split into numbers             2027-02-14
       "2026-13-45", with T00:00:00 added           Invalid Date
    == Asia/Shanghai
       new Date("2026-03-15"), shown locally        2026-03-15
       new Date(y, m - 1, d), shown locally         2026-03-15
       new Date(s + "T00:00:00"), shown locally     2026-03-15
       picked date, sent as JSON                    2026-03-14   <- wrong day
       picked date, sent as a local date string     2026-03-15
       "2026-13-45", split into numbers             2027-02-14
       "2026-13-45", with T00:00:00 added           Invalid Date

## Clean up

The containers are removed when the script ends. The image `node:24-alpine` stays.

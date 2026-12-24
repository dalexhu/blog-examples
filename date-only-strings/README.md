# A date-only string in three time zones

Reads `"2026-03-15"` and sends a picked date as JSON, in Edmonton, UTC and
Shanghai. Each side of UTC loses a day in one direction.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == America/Edmonton
       new Date("2026-03-15"), shown locally        2026-03-14   <- wrong day
       new Date(y, m - 1, d), shown locally         2026-03-15
       picked date, sent as JSON                    2026-03-15
       picked date, sent as a local date string     2026-03-15
    == UTC
       new Date("2026-03-15"), shown locally        2026-03-15
       new Date(y, m - 1, d), shown locally         2026-03-15
       picked date, sent as JSON                    2026-03-15
       picked date, sent as a local date string     2026-03-15
    == Asia/Shanghai
       new Date("2026-03-15"), shown locally        2026-03-15
       new Date(y, m - 1, d), shown locally         2026-03-15
       picked date, sent as JSON                    2026-03-14   <- wrong day
       picked date, sent as a local date string     2026-03-15

## Clean up

The containers are removed when the script ends. The image `node:24-alpine` stays.

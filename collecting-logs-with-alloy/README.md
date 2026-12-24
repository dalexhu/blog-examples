# Collecting logs with Alloy

Alloy reads a log file and receives syslog, cleans the entries and sends them to
Loki. All logs and secrets are made up.

It shows:

- a Java stack trace joined into one entry
- `level` as a label, `request_id` as structured metadata
- passwords and tokens replaced before sending
- health checks and very old lines dropped, and counted by reason
- a syslog device named by its address, because its message says `localhost`

## Requirements

Docker with Compose v2. No port is opened on the host. Inside Docker the example
uses the documentation network 192.0.2.0/24.

## Run

    ./run.sh

It takes about a minute, longer the first time because of the downloads.

## Expected output

- `{job="app"}`: six entries. No `/healthz`, no line from 2020, three `<redacted>`.
- `request_id="req-0006"`: one entry with the whole stack trace.
- `{job="syslog"}`: `disk 3 has bad sectors`.
- Dropped lines: `health_check` 2, `too_old` 1.

## Clean up

`run.sh` removes its containers, network and volume when it ends, also after an
error. If it was killed: `docker compose down -v`.

This is a demo: Loki runs with its built-in configuration, without authentication
and without retention.

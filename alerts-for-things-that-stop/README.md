# Alerts for things that stop

Prometheus rules for metrics and jobs that go silent, with promtool tests that
prove when each rule fires and when it stays quiet.

Shown by `tests.yml`:

- a rule on the age of a metric is silent once the metric is gone
- an alert that is firing clears itself when its metric disappears
- `absent()` without a name stays quiet while any other series exists
- comparing with the last 14 days finds a metric that stopped, but not one that never existed
- comparing with a list (`expected:backup`) finds both

## Requirements

Docker. Nothing is started permanently and no port is opened.

## Run

    ./run.sh

Another Prometheus version: `IMAGE=prom/prometheus:v2.53.3 ./run.sh`

## Expected output

`8 rules found`, then `SUCCESS` for the tests, exit code 0. To see a test fail,
change one `exp_alerts` in `tests.yml` and run it again.

## Clean up

The containers remove themselves. `docker rmi prom/prometheus:v3.5.0` removes the image.

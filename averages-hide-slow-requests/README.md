# What an average response time hides

Made-up request times, and what the average and the percentiles say about them.
The second part gives Prometheus histograms to `promtool` and shows how far the
calculated p95 is from the real one.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == 1000 requests
                                  average     p50         p95         p99         slowest
    all take 150 ms               150 ms      150 ms      150 ms      150 ms      150 ms
    98% 50 ms, 2% 5 s             149 ms      50 ms       50 ms       5000 ms     5000 ms
    nine in ten 60 ms, rest 960   150 ms      60 ms       960 ms      960 ms      960 ms
    == two servers, one of them is slow and gets less traffic
                                  requests    p95
    server A                      9900        50 ms
    server B                      100         4000 ms
    average of the two p95                    2025 ms
    p95 of all requests                       50 ms
    == a page makes several requests, each has a 1% chance to be slow
    1 requests                    1% of the pages are slow
    10 requests                   10% of the pages are slow
    50 requests                   39% of the pages are slow
    100 requests                  63% of the pages are slow
    == the server hangs for 10 s, one client asks every 100 ms for 60 s
                                  requests    p95         p99
    waits for the answer          501         10 ms       10 ms
    keeps to its timetable        600         7000 ms     9400 ms
    == Prometheus, in seconds
    histogram_quantile(0.95, rate(wide_bucket[5m]))
        0.955
    histogram_quantile(0.95, rate(narrow_bucket[5m]))
        0.1475
    histogram_quantile(0.95, rate(small_bucket[5m]))
        1
    avg(histogram_quantile(0.95, rate(two_bucket[5m])))
        2.3025
    histogram_quantile(0.95, sum by (le) (rate(two_bucket[5m])))
        0.09547738693467339
    promtool says: SUCCESS

## Clean up

The containers are removed when the script ends. The images `node:24-alpine` and
`prom/prometheus:v3.5.0` stay.

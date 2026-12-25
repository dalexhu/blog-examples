# Browser tests with a fake and a real backend

One page, two sets of Playwright tests: `*.mock.spec.ts` answers every request itself, `*.live.spec.ts` uses
the real backend. The demo makes one change at a time and shows which set notices. `lessons.spec.ts` holds
pairs of tests, one written badly and one written well.

## Requirements

Docker, and internet access. The image with the browsers is large (more than 2 GB).

## Run

    ./run.sh

## Expected output

RED is expected wherever the demo breaks something on purpose.

    == one mistake at a time
       no mistake                                     mock: green  real backend: green
       the backend renames total to amount            mock: green  real backend: RED
       no message when loading fails                  mock: RED    real backend: green
       the Cancel button calls a wrong address        mock: green  real backend: RED
    == A-2 is on the page, the test says it is gone
       gone, checked at once                          green
       gone, checked after the list is there          RED
    == a request the test forgot
       forgotten request, no guard                    green
       forgotten request, with a guard                RED
       only asks for the page                         RED
       same address, another method                   RED
    == the list takes 1.5 seconds
       waiting half a second                          RED
       waiting for the row                            green
    == a redesign renames the CSS class
       found by class                                 RED
       found by role and name                         green
    == the button becomes an icon without a name
       found by class                                 green
       found by role and name                         RED
    == a test that fails the first time and passes the second
       --retries=1                                    green
       --retries=1 --fail-on-flaky-tests              RED
    == the test with the real backend stops before it clicks Cancel
       cancels an order                               RED
       still there: nothing
    == two failing tests, and what they leave behind
       cleans up on its last line                     RED
       cleans up in afterEach                         RED
       still there: E2E-last-line

## Clean up

The container is removed when it ends. The image `mcr.microsoft.com/playwright:v1.66.1-noble` stays.

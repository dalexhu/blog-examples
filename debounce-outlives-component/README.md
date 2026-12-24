# A debounced call that outlives its component

Test A types into a form and ends. Its debounced lookup is still waiting, and on a
slow machine it fires during test B, which fails. Cancelling the call on unmount
fixes it. The last tests show that lodash and two VueUse helpers do not cancel by
themselves. The failure in the second run is the point of the example.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == fast machine
     ✓ leaky form > test A fills in the form and ends
     ✓ leaky form > test B expects no lookup
     ✓ fixed form > test A fills in the form and ends
     ✓ fixed form > test B expects no lookup
    lodash debounce: 1 call(s) after unmount
     ✓ after unmount > lodash debounce still calls
    VueUse useDebounceFn: 1 call(s) after unmount
     ✓ after unmount > VueUse useDebounceFn still calls
    VueUse watchDebounced: 1 call(s) after unmount
     ✓ after unmount > VueUse watchDebounced still calls
          Tests  7 passed (7)
    == slow machine: test B takes 120 ms longer
     ✓ leaky form > test A fills in the form and ends
     × leaky form > test B expects no lookup
     ✓ fixed form > test A fills in the form and ends
     ✓ fixed form > test B expects no lookup
    ⎯⎯⎯⎯⎯⎯⎯ Failed Tests 1 ⎯⎯⎯⎯⎯⎯⎯
          Tests  1 failed | 3 passed | 3 skipped (7)

## Clean up

The containers are removed when the script ends. The image `node:24-alpine` stays.

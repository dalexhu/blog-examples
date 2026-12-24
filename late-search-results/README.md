# Search results that arrive late

A search for "a" is slower than the one for "ab" that follows it. The script
shows which result stays on the page, without protection, with
a counter and with `AbortController`.

It also shows a loading indicator that disappears too early, page 2 of a search
nobody made, and a save that was cancelled but went through.

## Requirements

Docker. No packages are downloaded besides the image.

## Run

    ./run.sh

It takes about five seconds.

## Expected output

    == search for "a", then for "ab"
    no protection   : filter "ab", rows "a page 1"
    200 ms apart    : filter "ab", rows "a page 1"
    latest only     : filter "ab", rows "ab page 1"
    abort           : filter "ab", rows "ab page 1"
                      searches the server finished: 2 of 2
    abort, two steps: filter "ab", rows "a page 1"
    ... and a check : filter "ab", rows "ab page 1"
    == is it still loading when the first search ends?
    every search turns it off: loading = false, second search still running
    latest only turns it off: loading = true, second search still running
    == search "a", type "ab" without searching, then click page 2
    reads the form    : ab page 2
    remembers a search: a page 2
    == abort a save
    browser: AbortError, records saved on the server: 1

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.

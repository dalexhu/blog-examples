# Numbers in the browser

Long IDs that lose their last digits in `JSON.parse`, decimals that round the
"wrong" way, and what `Number` and `parseFloat` make of text from an input.

## Requirements

Docker. No packages are downloaded besides the image.

## Run

    ./run.sh

## Expected output

    == two orders with long IDs
    sent by the server: [{"id":1234567890123456788},{"id":1234567890123456789}]
    after JSON.parse:   1234567890123456800 1234567890123456800 - the same? true
    largest safe number: 9007199254740991
    sent as text:       1234567890123456788 1234567890123456789 - the same? false
    read from the source: 1234567890123456789
    BigInt back to JSON: TypeError: Do not know how to serialize a BigInt
    == decimals
    0.1 + 0.2 = 0.30000000000000004
    1.005 to two places: 1.00 - 1.255: 1.25 - 1.375: 1.38
    Intl.NumberFormat:   1.01
    what 1.005 really is: 1.00499999999999989342
    19.99 * 100 = 1998.9999999999998 - cut off: 1998 - rounded: 1999
    three times 0.335, each rounded: 1.02 - rounded at the end: 1.01
    == text from an input
    ""       Number: 0     parseFloat: NaN
    " "      Number: 0     parseFloat: NaN
    "1,234"  Number: NaN   parseFloat: 1
    "1,5"    Number: NaN   parseFloat: 1
    "12abc"  Number: NaN   parseFloat: 12
    "1e3"    Number: 1000  parseFloat: 1000
    strict:  | 12.5 | Error: not a number: 1,5 | Error: too large
    == sorting
    sort():                1 10 100 9
    sort((a, b) => a - b): 1 9 10 100

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.

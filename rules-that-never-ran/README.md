# Element Plus form rules in Vitest

The same tests for one form, run twice: with the default settings of Vitest, and
with Element Plus inlined. With the default settings, four tests fail because the
validation library is not loaded properly. That is the point of the example.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == the same package, loaded in two ways
    import x from ...         an object with default
    require(...).default      the class
    new x()                   TypeError: asyncValidator is not a constructor
    == Vitest, default settings
    passed  "12" shows no error
    failed  "abc" is not saved
    failed  "abc" shows the error
    passed  "12" is saved
    failed  "12" is valid when only this field is checked
    failed  the rule was called
    == Vitest, element-plus inlined
    passed  "12" shows no error
    passed  "abc" is not saved
    passed  "abc" shows the error
    passed  "12" is saved
    passed  "12" is valid when only this field is checked
    passed  the rule was called

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.

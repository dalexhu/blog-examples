# Which test notices a renamed field?

The backend renames `total` to `amount`. Five small tests run against both releases:
a unit test on each side, a contract check on each side, and a smoke test with both together.
Then the contract is used on a mock that nobody has updated.

- `contract/order.schema.json` is the agreement
- `contract/check.mjs` compares data with it
- `demo.mjs` runs the tests and prints who noticed

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    backend release 1
      pass  backend unit test
      pass  frontend unit test, on the mock
      pass  contract: the backend response
      pass  contract: the frontend mock
      pass  smoke: both together
    backend release 2
      pass  backend unit test
      pass  frontend unit test, on the mock
      FAIL  contract: the backend response
              "the order must have required property 'total'"
      pass  contract: the frontend mock
      FAIL  smoke: both together
              'Order A-1: $NaN'
    a mock nobody updated
      FAIL  contract: the frontend mock
              '/status must be equal to one of the allowed values; /total must be number'

## Clean up

Nothing to do: the container is removed when it ends.

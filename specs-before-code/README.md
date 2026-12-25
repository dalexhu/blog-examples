# What OpenSpec checks, and what it doesn't

A small spec, and four short experiments, on an older and a newer version of OpenSpec:

- a wish instead of a requirement
- two rules that contradict each other
- two changes to the same rule, archived one after the other
- the same again, when no scenario was added

No AI is involved: only the command-line tool and a few Markdown files.

## Requirements

Docker, and internet access to install the tool inside the container.

## Run

    ./run.sh

## Expected output

The part to compare is `archive csv`. The older version replaces the rule and the row limit is
gone. The newer one refuses, because a scenario would be lost. It doesn't notice when only the
sentence is different (`archive csv2`).

    ######## OpenSpec 1.3.1
      archive limit: ok
      archive csv: ok
        the rule is now: The system SHALL export the orders of the signed-in user as CSV.

    ######## OpenSpec 2.4.2
      archive limit: ok
      archive csv: refused
        the rule is now: The system SHALL export the orders of the signed-in user, at most 10000 rows.
      archive limit2: ok
      archive csv2: ok
        the rule is now: The system SHALL export the orders of the signed-in user as CSV.

## Clean up

Nothing to do: the containers are removed when they end.

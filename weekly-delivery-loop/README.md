# Weekly releases: wait for everything, or leave on time?

A small model of a team that starts an iteration every week. Stories take longer or shorter
than estimated. One policy holds the release until every story is done. The other releases on
the planned day and carries unfinished stories into the next iteration.

It shows that waiting costs releases, and that planning fewer stories helps but does not
bring them back. The assumptions are at the top of `plan.py`. The numbers describe the model,
not a real team, and it leaves out bugs, reviews and people waiting for each other.

## Requirements

Docker. No network access is needed once the image is there.

## Run

    ./run.sh

## Expected output

    == 26 weeks, 200 runs, averages
       wait until everything is done, planned 100%: 18.4 releases, 192.0 stories
       wait until everything is done, planned  75%: 22.0 releases, 170.2 stories
       leave on time, carry the rest, planned 100%: 26.0 releases, 225.0 stories
       leave on time, carry the rest, planned  75%: 26.0 releases, 183.5 stories

## Clean up

The container is removed when the script ends. The image `python:3.13-slim` stays.

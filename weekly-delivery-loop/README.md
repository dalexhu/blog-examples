# Weekly releases: wait for everything, or leave on time?

A small model of a team that starts an iteration every week. Stories take longer or shorter
than estimated. One policy holds the release until every story is done. The other releases on
the planned day and carries unfinished stories into the next iteration.

It shows that waiting costs releases, and that planning fewer stories helps but does not
bring them back. The assumptions are at the top of `plan.py`. The numbers describe the model,
not a real team, and it leaves out bugs, reviews and people waiting for each other.

The percentage is a limit for the plan. The first story that does not fit waits for the next
iteration, so the plan is usually not quite full. The 26 releases of the second policy are an
assumption, not a result.

## Requirements

Docker. No network access is needed once the image is there.

## Run

    ./run.sh

## Expected output

    == 26 weeks, 200 runs, averages
       wait until everything is done, plan up to 100%: 18.4 releases, 174.4 stories, 312.3 estimated days
       wait until everything is done, plan up to  75%: 21.6 releases, 153.9 stories, 276.3 estimated days
       leave on time, carry the rest, plan up to 100%: 26.0 releases, 199.2 stories, 357.2 estimated days
       leave on time, carry the rest, plan up to  75%: 26.0 releases, 165.4 stories, 296.7 estimated days

## Clean up

The container is removed when the script ends. The image `python:3.13-slim` stays.

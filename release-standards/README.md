# Is it the tested version that goes to production?

Small Git repositories that follow rules many release standards contain, and show what
really happens.

- [demo.sh](demo.sh): a hotfix that never reached uat, a branch that moved on after it was
  accepted, a linter that repairs its own copy, and rollback commands that don't run
- [check-release.sh](check-release.sh): four questions to ask before a commit goes to
  production. It only reads the repository, so you can copy it into yours.

It expects these conventions: a branch `release` with what is in production, a tag `v...` on
every release, a tag `accepted-...` on every accepted commit, and migrations in `db/migration`.

## Requirements

Docker. The first run downloads the Node.js image, Git and ESLint.

## Run

    ./run.sh

In your own repository:

    ./check-release.sh <commit> [production branch]

## Expected output

    == a hotfix went to release and develop, then uat is merged into release
      uat, where the feature was accepted           tests pass
      release before the merge                      tests pass
      release after the merge, no conflicts         TESTS FAIL
      the same files as in uat                      no
    == the same, but release may only move forward to a commit of uat
      git merge --ff-only uat                       refused: Not possible to fast-forward
      uat after the hotfix came down                TESTS FAIL
      uat after quotes were corrected               tests pass
      release, moved forward                        tests pass
      the same commit as uat                        yes
    == uat was accepted on Thursday, and somebody merged into it afterwards
      accepted                                      Add quotes
      released from the branch uat                  Add quotes, Try a new menu
    == the pipeline runs the linter with --fix
      eslint                                        exit 1
      eslint --fix                                  exit 0
      the file in the pipeline                      const rate = 5; console.log(rate)
      the file in the commit                        let rate = 5; console.log(rate)
    == rollback commands, as written in the standard
      git revert <the merge>                        is a merge but no -m option was given
      git revert -m 1 <the merge>                   works on the code; V2__quotes.sql is gone from the repository, not from the database
      docker rollback web                           unknown command: docker rollback
    == check-release.sh
    -- all is well
      ok   contains everything that is in production
      ok   this very commit was accepted: accepted-1
      ok   existing migration files match the production branch
      ok   the version to go back to: v1.0
           brings: Add quotes
           new migrations: db/migration/V2__quotes.sql
    -- uat moved on after it was accepted
      ok   contains everything that is in production
      NO   nobody accepted this commit
      ok   existing migration files match the production branch
      ok   the version to go back to: v1.0
           brings: Add quotes; Try a new menu
           new migrations: db/migration/V2__quotes.sql
    -- a hotfix is only in production
      NO   lacks what is only in production: Fix rounding of fees
      ok   this very commit was accepted: accepted-1
      ok   existing migration files match the production branch
      ok   the version to go back to: v1.0.1
           brings: Add quotes
           new migrations: db/migration/V2__quotes.sql
    -- an old migration was edited
      ok   contains everything that is in production
      ok   this very commit was accepted: accepted-1
      NO   an existing migration was edited, deleted or replaced: db/migration/V1__orders.sql
      ok   the version to go back to: v1.0
           brings: Bigger ids
           new migrations: none
    -- nobody knows what is running
      ok   contains everything that is in production
      ok   this very commit was accepted: accepted-1
      ok   existing migration files match the production branch
      NO   production has no version tag, so there is nothing to go back to
           brings: Add quotes
           new migrations: db/migration/V2__quotes.sql
    -- a migration was deleted
      ok   contains everything that is in production
      ok   this very commit was accepted: accepted-1
      NO   an existing migration was edited, deleted or replaced: db/migration/V1__orders.sql
      ok   the version to go back to: v1.0
           brings: Delete V1
           new migrations: none
    -- same contents behind a symbolic link
      ok   contains everything that is in production
      ok   this very commit was accepted: accepted-1
      NO   an existing migration was edited, deleted or replaced: db/migration/V1__orders.sql
      ok   the version to go back to: v1.0
           brings: Replace V1 with a link
           new migrations: none

## Clean up

The container and its image are removed when the script ends. The Node.js image stays,
and so does Docker's build cache.

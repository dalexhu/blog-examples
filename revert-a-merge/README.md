# Merging a branch again after the merge was reverted

Each case starts with a new small repository. A branch adds `export.txt` and
`button.txt`, it is merged, and the merge is reverted. The script then merges the
branch again in different ways and lists the files that arrive.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == reverting a merge without -m
    git revert <merge>                                error: commit <id> is a merge but no -m option was given.
    == merged, then reverted
    files on main                                     app.txt other.txt
    commits git still wants to merge                  0
    git merge feature                                 Already up to date.
    == the branch is repaired in a new file, and merged again
    git merge feature                                 ok
    files on main                                     app.txt fix.txt other.txt
    == the branch is repaired in export.txt, and merged again
    git merge feature                                 CONFLICT (modify/delete): export.txt deleted in HEAD and modified in feature.
    == the reverted main is merged into the branch
    git merge main                                    ok
    files on feature                                  app.txt other.txt
    == revert the revert first, then merge
    git merge feature                                 ok
    files on main                                     app.txt button.txt export.txt other.txt
    export.txt                                        fixed
    == or make new commits of the branch, and merge those
    git merge feature                                 ok
    files on main                                     app.txt button.txt export.txt other.txt
    export.txt                                        fixed
    == it was a squash merge
    git merge feature                                 ok
    files on main                                     app.txt button.txt export.txt other.txt
    export.txt                                        fixed

## Clean up

The container and its repositories are gone when the script ends. The image
`alpine/git:v2.49.1` stays.

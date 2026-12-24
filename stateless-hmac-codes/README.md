# Verification codes without storage

Six-digit codes computed from a key: how often one can be used, how easily it is
guessed, and a reset link that stops working once the password has changed.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == a six-digit code, valid for 15 minutes, nothing stored
       first use accepted: True, second use: True, 10 minutes later: True, 16 minutes later: False
       after asking for a new code, the old one still works: True
    == guessing, without a limit on attempts
       codes accepted at the same moment: 31 of 1,000,000
            5 attempts: 0.02% chance of a hit
         1000 attempts: 3.05% chance of a hit
        22000 attempts: 49.44% chance of a hit
        90000 attempts: 93.86% chance of a hit
       simulated, 200 accounts with 22000 guesses each: 48% broken into
    == a password reset link signed together with the current password hash
       before the reset: True
       same link after the reset: False
       link changed to another user: False

## Clean up

The container is removed when the script ends. The image
`python:3.13-slim` stays.

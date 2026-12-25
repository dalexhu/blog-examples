# What logging out does to a JWT

Somebody has a copy of a token. The script checks how long it works after logging
out, changing the role, or disabling the account, and compares ways to end it. The
time is simulated. The key in `demo.mjs` is only for this demo.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == the token is valid for 8 hours, somebody has a copy of it
    signed in                                 200 admin
    logged out, the cookie is deleted         200 admin
    Ann is no longer an admin                 200 admin
    the account is disabled                   200 admin
    after 7 h 59 min                          200 admin
    after 8 h 1 min                           401
    == logged out at minute 0, how long does the copy work?
    8 hours                                   480 min
    15 minutes                                15 min
    8 hours, token on a denylist              not at all
    8 hours, version in the user table        not at all
    == two servers, the denylist is in memory
    logged out on server A                    A 401           B 200 admin
    server A restarts                         A 200 admin
    == a token without an expiry date, ten years later
    jsonwebtoken                              accepted
    jsonwebtoken, maxAge 8h                   refused: maxAge exceeded
    jose                                      accepted
    jose, requiredClaims exp                  refused: missing required "exp" claim
    == refresh tokens that work only once
    the thief uses the stolen r1              new r2
    Ann uses her r1                           401, all ended
    the thief uses r2                         401

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.

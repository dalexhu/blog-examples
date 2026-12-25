#!/bin/sh
# Runs inside the Redis container: v3 and v4 of an application share one cache, each with its own keys.
redis-server --save '' --daemonize yes > /dev/null; until redis-cli ping > /dev/null 2>&1; do sleep 0.1; done
r() { redis-cli "$@"; }
warm() { r flushall > /dev/null; r sadd cache:versions v3 v4 > /dev/null; r set user:v3:1042 old > /dev/null; r set user:v4:1042 old > /dev/null; }
sees() { v=$(r get user:$1:1042); echo "${v:-nothing, asks the database}"; }
row() { printf '%-52s%s\n' "$1" "$2"; }
own() { r del user:$1:1042 > /dev/null; }                                                  # only its own key
all() { for v in $(r smembers cache:versions); do r del user:$v:1042 > /dev/null; done; }  # every version that has signed up

echo '== two versions run at the same time, one of them changes the row'
warm; own v4; row 'v4 deletes its own key, v3 reads' "$(sees v3)"
warm; own v3; row 'v3 deletes its own key, v4 reads' "$(sees v4)"
warm; all;    row 'v4 deletes the keys of all versions, v3 reads' "$(sees v3)"
warm; all;    row 'v3 deletes the keys of all versions, v4 reads' "$(sees v4)"
echo '== v4 runs alone, changes the row, and is rolled back to v3'
warm; r srem cache:versions v3 > /dev/null; all; row 'v3 had been taken off the list' "$(sees v3)"
warm; all; row 'v3 was still on the list' "$(sees v3)"

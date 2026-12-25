# When set -e stops a script, and when it does not

Each case runs as a small script of its own. "went on" means that the line after
the case was reached. `false` stands for any command that fails.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == something failed, with set -e only
    false                                                   stopped, exit 1
    false | gzip > /tmp/x.gz                                went on, exit 0
    == something failed, with set -euo pipefail
    false | gzip > /tmp/x.gz                                stopped, exit 1
    v=$(false)                                              stopped, exit 1
    f() { local v=$(false); }; f                            went on, exit 0
    f() { local v; v=$(false); }; f                         stopped, exit 1
    export v=$(false)                                       went on, exit 0
    v=$(false; echo partial)                                went on, exit 0
    shopt -s inherit_errexit; v=$(false; echo partial)      stopped, exit 1
    echo "size: $(false)"                                   went on, exit 0
    while read -r x; do :; done < <(false)                  went on, exit 0
    false & wait                                            went on, exit 0
    false & wait $!                                         stopped, exit 1
    false && true                                           went on, exit 0
    == a function that fails in the middle
    f                                                       stopped
    if f; then :; fi                                        still running
    f || echo failed                                        still running
    f && echo fine                                          still running fine
    == nothing went wrong, with set -euo pipefail
    n=$(grep -c ERROR /tmp/log)                             stopped, exit 1
    n=$(grep -c ERROR /tmp/log || true)                     went on, exit 0
    first=$(cat /tmp/log | head -1)                         went on, exit 0
    first=$(cat /tmp/big | head -1)                         stopped, exit 141
    first=$(head -1 /tmp/big)                               went on, exit 0
    i=0; ((i++))                                            stopped, exit 1
    i=0; i=$((i + 1))                                       went on, exit 0
    diff /tmp/log /tmp/big > /tmp/d                         stopped, exit 1
    [ -f /tmp/nope ] && echo found                          went on, exit 0
    f() { [ -f /tmp/nope ] && echo found; }; f              stopped, exit 1
    == a search that cannot read its file
    n=$(grep -c ERROR /tmp/nope || true)                    went on, exit 0
    n=$(grep -c ERROR /tmp/nope) || [ $? = 1 ]              stopped, exit 1
    n=$(grep -c ERROR /tmp/log) || [ $? = 1 ]               went on, exit 0

## Clean up

The container is removed when the script ends. The image `bash:5.2` stays.

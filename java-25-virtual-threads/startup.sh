#!/bin/sh
# Start-up time with and without an AOT cache. Runs inside the container.
set -eu
javac -d classes /src/Hello.java
jar --create --file app.jar -C classes .
java -XX:AOTCacheOutput=app.aot -cp app.jar Hello >/dev/null 2>&1
ms() { s=$(date +%s%N); for i in 1 2 3 4 5 6 7 8 9 10; do "$@"; done; echo $((($(date +%s%N) - s) / 10000000)); }
ms java -cp app.jar Hello >/dev/null
echo "start, ten runs on average:       $(ms java -cp app.jar Hello) ms"
echo "the same with an AOT cache:       $(ms java -XX:AOTCache=app.aot -cp app.jar Hello) ms"

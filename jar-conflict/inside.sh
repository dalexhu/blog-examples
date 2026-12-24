#!/bin/bash
set -eu
cp /src/pom.xml /src/App.java .
mvn -q -B dependency:copy-dependencies -DoutputDirectory=lib > /dev/null
mvn -q -B dependency:copy -Dartifact=org.apache.poi:poi:3.15 -DoutputDirectory=old > /dev/null
mkdir out x; javac -cp 'lib/*' -d out App.java
# somebody's old library, with an old POI unpacked inside
(cd x; jar xf ../old/poi-3.15.jar; jar cf ../old-report.jar org)
LIB=$(ls lib/*.jar | paste -sd: -)
run() { java -Dlog4j2.StatusLogger.level=OFF -cp "$1" App 2>&1 | grep -v -i 'log4j'; }

echo "== without the old library";               run "out:$LIB"
echo "== with it, found first";                 run "out:old-report.jar:$LIB"
echo "== with it, found last";                  run "out:$LIB:old-report.jar"
echo "== what Maven knows about POI";           cp old-report.jar lib/; mvn -B dependency:tree | grep -oE 'org.apache.poi:[^ ]*' | sed 's/^/  /'
echo "== what is really in the lib directory";  bash /src/find-duplicates.sh lib || true
echo "== what the JVM says";                    java -Xlog:class+load -cp "out:old-report.jar:$LIB" App 2>&1 | grep 'poi.util.XMLHelper source' | sed 's/^.*org/  org/'
rm lib/old-report.jar
echo "== after removing it";                    bash /src/find-duplicates.sh lib && echo "  no duplicates"

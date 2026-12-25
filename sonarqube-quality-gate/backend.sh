#!/bin/bash
# Runs inside the Maven container: two modules, and only one of them has tests.
set -eu
cp -r /src/backend /w; cd /w
mvn -q -B verify > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }

scan() { # label, more settings
  local label=$1; shift
  mvn -B org.sonarsource.scanner.maven:sonar-maven-plugin:5.8.0.7211:sonar -Dsonar.projectKey=api \
    -Dsonar.qualitygate.wait=true "$@" > /tmp/log 2>&1 || { tail -30 /tmp/log; exit 1; }
  echo "api: $label"
  for module in core app; do
    curl -s -H "Authorization: Bearer $SONAR_TOKEN" \
      "$SONAR_HOST_URL/api/measures/component_tree?component=api&metricKeys=coverage&qualifiers=FIL" |
      grep -oE "\"path\":\"$module/src/main[^}]*\"value\":\"[0-9.]+" | sed -E "s/.*:\"/        coverage of $module: /; s/$/ %/"
  done
  curl -s -H "Authorization: Bearer $SONAR_TOKEN" "$SONAR_HOST_URL/api/measures/component?component=api&metricKeys=lines_to_cover" |
    grep -oE '"value":"[0-9]+' | sed 's/.*"/        lines to cover: /'
}
scan 'one report per module, as JaCoCo does it'
all="-Dsonar.coverage.jacoco.aggregateXmlReportPaths=$PWD/app/target/site/jacoco-aggregate/jacoco.xml"
scan 'one report for all modules' "$all"
scan 'the same, and the test files are left out of the scan' "$all" '-Dsonar.test.exclusions=**/*'

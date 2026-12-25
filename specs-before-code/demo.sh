#!/bin/sh
# Runs inside the container: a small spec, and what the tool does and does not notice.
set -eu
export OPENSPEC_TELEMETRY=0
mkdir /work && cd /work
openspec init --tools none . >/dev/null 2>&1
mkdir -p openspec/specs/export
cat > openspec/specs/export/spec.md <<'S'
# export Specification

## Purpose
Users download their orders as a file, for their own records.

## Requirements
### Requirement: Export orders
The system SHALL export the orders of the signed-in user.

#### Scenario: Only own orders
- **WHEN** Ann exports
- **THEN** the file contains only Ann's orders
S

git init -q . && git add -A && git -c user.name=demo -c user.email=demo@example.com commit -qm start

change() { # name, box, text of the delta
  mkdir -p "openspec/changes/$1/specs/export"
  printf '# %s\n\n## Why\nUsers asked for this several times, and support answers the same question every week.\n\n## What Changes\n- %s\n' "$1" "$1" > "openspec/changes/$1/proposal.md"
  printf '## 1. Work\n- [%s] 1.1 Build it\n' "$2" > "openspec/changes/$1/tasks.md"
  printf '%s\n' "$3" > "openspec/changes/$1/specs/export/spec.md"
}
check() { if openspec validate "$1" --strict > /tmp/out 2>&1; then echo "  $1: passes"; else echo "  $1: refused"; grep 'ERROR' /tmp/out | sed 's/^.*\] /    /'; fi; }

echo "== a wish instead of a requirement"
change wish ' ' '## ADDED Requirements
### Requirement: Fast export
The export should be fast.'
check wish

echo "== two rules that contradict each other"
change contradict ' ' '## ADDED Requirements
### Requirement: Keep files
The system SHALL keep every exported file for one year.

#### Scenario: Old file
- **WHEN** a file is six months old
- **THEN** it can still be downloaded

### Requirement: Clean up files
The system SHALL delete every exported file after one day.

#### Scenario: Yesterday
- **WHEN** a file is two days old
- **THEN** it is gone'
check contradict

echo "== two changes, both written from the same starting point"
change limit x '## MODIFIED Requirements
### Requirement: Export orders
The system SHALL export the orders of the signed-in user, at most 10000 rows.

#### Scenario: Only own orders
- **WHEN** Ann exports
- **THEN** the file contains only the orders of Ann

#### Scenario: Too many rows
- **WHEN** Ann has 10001 orders
- **THEN** the export is refused with a clear message'
change csv x '## MODIFIED Requirements
### Requirement: Export orders
The system SHALL export the orders of the signed-in user as CSV.

#### Scenario: Only own orders
- **WHEN** Ann exports
- **THEN** the file contains only the orders of Ann'
check limit; check csv
finish() { # archive two changes, show the rule after each
  for c in "$1" "$2"; do
    if openspec archive "$c" --yes > /tmp/out 2>&1; then echo "  archive $c: ok"; else echo "  archive $c: refused"; fi
    echo "    the rule is now: $(grep 'SHALL export' openspec/specs/export/spec.md)"
  done
}
finish limit csv

echo "== the same, but only the sentence changes and the scenarios stay"
rm -rf openspec/changes/limit openspec/changes/csv openspec/changes/archive
git checkout -q -- openspec/specs
rule() { printf '## MODIFIED Requirements\n### Requirement: Export orders\n%s\n\n#### Scenario: Only own orders\n- **WHEN** Ann exports\n- **THEN** the file contains only the orders of Ann\n' "$1"; }
change limit2 x "$(rule 'The system SHALL export the orders of the signed-in user, at most 10000 rows.')"
change csv2 x "$(rule 'The system SHALL export the orders of the signed-in user as CSV.')"
finish limit2 csv2

---
id: T-0004
title: Add make check-tests failing when a workflow or action lacks tests/<name>/
kind: library
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-003
decomposed_from: ""
implements: []
depends_on: [T-0001]
awaits: []
lanes: []
touches: [Makefile, scripts]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
make check-tests fails when any workflow or action has no tests directory.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
scripts/check-tests.sh with seeded-violation tests (#1, #8).

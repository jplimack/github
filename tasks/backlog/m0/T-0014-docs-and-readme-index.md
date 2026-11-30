---
id: T-0014
title: Add docs/ pages for each workflow and action and the README index with a check
kind: chore
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-005
decomposed_from: ""
implements: []
depends_on: [T-0009, T-0011]
awaits: []
lanes: []
touches: [docs, README.md]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
make check-docs fails when a workflow or action lacks docs/<name>.md or a README index entry.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
docs/ for every workflow and action plus the README index, enforced by make check-docs.

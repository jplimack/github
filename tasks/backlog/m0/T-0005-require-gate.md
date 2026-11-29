---
id: T-0005
title: Run check-tests in ci-gate and document the main ruleset
kind: chore
state: draft
size: XS
project: github
repos: [github]
groups: []
part_of: E-003
decomposed_from: ""
implements: []
depends_on: [T-0003, T-0004]
awaits: [D-005]
lanes: []
touches: [.github/workflows/ci.yaml, docs]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A PR without tests for a new workflow cannot merge.

## Readiness
Draft: outlined at setup, not groomed.

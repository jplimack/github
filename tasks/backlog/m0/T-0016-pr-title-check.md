---
id: T-0016
title: Check that PR titles are conventional commits
kind: chore
state: done
size: XS
project: github
repos: [github]
groups: []
part_of: E-002
decomposed_from: ""
implements: []
depends_on: [T-0003]
awaits: []
lanes: []
touches: [.github/workflows/ci.yaml]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A PR titled without a conventional prefix fails the check.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
Superseded by the conventional-commits workflow (#13), which checks every commit and the title.

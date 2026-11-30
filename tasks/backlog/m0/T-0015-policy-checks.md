---
id: T-0015
title: Add checks for SHA pins, runs-on inputs and top-level permissions
kind: library
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-003
decomposed_from: ""
implements: []
depends_on: [T-0004]
awaits: []
lanes: []
touches: [scripts, Makefile]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A seeded violation of each invariant fails make check-policy.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
scripts/check-policy.sh enforces SHA pins, permissions and runner inputs, with seeded tests.

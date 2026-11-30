---
id: T-0012
title: Test the composite action with bats against fixture go.mod files
kind: feature
state: cancelled
size: XS
project: github
repos: [github]
groups: []
part_of: E-001
decomposed_from: ""
implements: []
depends_on: [T-0011, T-0004]
awaits: []
lanes: []
touches: [tests/resolve-go-version]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
The action's test passes for go and toolchain lines and fails clearly when go.mod is missing.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
Cancelled: actions/setup-go with go-version-file does the same; the action was removed in #7.

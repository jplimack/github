---
id: T-0011
title: Add a composite action that resolves the Go version from go.mod
kind: library
state: cancelled
size: S
project: github
repos: [github]
groups: []
part_of: E-001
decomposed_from: ""
implements: []
depends_on: [T-0001]
awaits: []
lanes: []
touches: [.github/actions/resolve-go-version]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A step reads the Go version from go.mod and exposes it as an output.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
Cancelled: actions/setup-go with go-version-file does the same; the action was removed in #7.

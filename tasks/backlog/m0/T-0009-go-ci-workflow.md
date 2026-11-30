---
id: T-0009
title: Add the reusable go-ci workflow with a runs-on input
kind: feature
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-001
decomposed_from: ""
implements: []
depends_on: [T-0003, T-0011]
awaits: [D-006]
lanes: []
touches: [.github/workflows/go-ci.yaml]
reuses: [T-0011]
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A caller runs go-ci on the runner of its choice, defaulting to ubuntu-latest.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
go-ci reusable workflow with a runs-on input (#1), extended in #11.

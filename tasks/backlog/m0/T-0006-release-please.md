---
id: T-0006
title: Configure release-please and its release workflow with the App token
kind: feature
state: draft
size: S
project: github
repos: [github]
groups: []
part_of: E-002
decomposed_from: ""
implements: []
depends_on: [T-0003]
awaits: [D-001, D-002]
lanes: []
touches: [release-please-config.json, .github/workflows/release.yaml]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
Merging a feat or fix PR opens a release PR that runs the gate, and merging it creates vX.Y.Z.

## Readiness
Draft: outlined at setup, not groomed.

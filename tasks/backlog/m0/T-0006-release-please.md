---
id: T-0006
title: Configure release-please and its release workflow with the App token
kind: feature
state: done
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

## Evidence
release-please with the GitHub App token cut v1.0.0, v2.0.0 and v2.1.0 (#1, #20).

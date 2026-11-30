---
id: T-0008
title: Test that the three tags resolve to one commit and a caller resolves @vX
kind: feature
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-002
decomposed_from: ""
implements: []
depends_on: [T-0007]
awaits: []
lanes: []
touches: [tests/release]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
A scheduled and post-release check fails if vX, vX.Y and vX.Y.Z differ.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
scripts/verify-tags.sh runs after every release; v2, v2.1 and v2.1.0 resolve to one commit.

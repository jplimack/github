---
id: T-0007
title: Move vX and vX.Y tags after each release
kind: feature
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-002
decomposed_from: ""
implements: []
depends_on: [T-0006]
awaits: [D-001, D-002]
lanes: []
touches: [.github/workflows/release.yaml]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
After a release, vX and vX.Y point at the new vX.Y.Z commit.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
scripts/floating-tags.sh moved v1, v2 and v2.1 on each release.

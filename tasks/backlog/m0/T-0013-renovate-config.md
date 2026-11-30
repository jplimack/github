---
id: T-0013
title: Add renovate.json with SHA pinning and validate it in CI
kind: chore
state: done
size: XS
project: github
repos: [github]
groups: []
part_of: E-004
decomposed_from: ""
implements: []
depends_on: [T-0003]
awaits: [D-003]
lanes: []
touches: [renovate.json]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
renovate-config-validator passes in CI and github-actions updates are pinned by digest.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
renovate.json validated in CI; Renovate runs for all repos.

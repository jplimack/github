---
id: T-0003
title: Add the repo's own CI on Ubicloud with one aggregate ci-gate job
kind: feature
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-003
decomposed_from: ""
implements: []
depends_on: [T-0002]
awaits: [D-001]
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
A PR runs lint and tests on ubicloud-standard-2 and a single ci-gate job fails if any of them fails or is skipped.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
ci.yaml on ubicloud-standard-2 with the single ci-gate check, required by the main ruleset (#1, #8).

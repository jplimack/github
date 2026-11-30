---
id: T-0002
title: Add make lint running actionlint and shellcheck at pinned versions
kind: chore
state: done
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
touches: [Makefile]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
make lint fails on a malformed workflow and passes on a valid one.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
make lint runs actionlint and shellcheck; the lint job is green on every PR (#1).

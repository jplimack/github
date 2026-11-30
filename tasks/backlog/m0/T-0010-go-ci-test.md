---
id: T-0010
title: Test go-ci with a fixture Go module on two runner labels
kind: feature
state: done
size: S
project: github
repos: [github]
groups: []
part_of: E-001
decomposed_from: ""
implements: []
depends_on: [T-0009]
awaits: []
lanes: []
touches: [tests/go-ci]
reuses: []
profile: ""
relates_to: []
derived_from: "AGENTS.md#outcomes"
groomed_with: ""
source_key: ""
metadata: {}
---

## Outcome
The go-ci test caller passes on ubuntu-latest and ubicloud-standard-2 and fails on a fixture with a failing test.

## Readiness
Draft: outlined at setup, not groomed.

## Evidence
test-go-ci runs go-ci on ubuntu-latest and ubicloud-standard-2.

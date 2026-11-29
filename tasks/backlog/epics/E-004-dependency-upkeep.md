---
id: E-004
title: Dependency upkeep: Renovate keeps SHA pins current
state: proposed
project: github
implements: []
---

## Outcome
Third-party actions stay pinned by SHA and are updated by Renovate PRs that pass the gate.

## Proven when
A Renovate PR bumps a pinned action and passes ci-gate.

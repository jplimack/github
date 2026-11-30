---
id: E-003
title: Test gate: no workflow or action merges untested
state: done
project: github
implements: []
---

## Outcome
A PR missing tests, or violating the repo invariants, cannot merge.

## Proven when
make check-tests and the policy checks fail on a seeded violation, and ci-gate is the only required check.

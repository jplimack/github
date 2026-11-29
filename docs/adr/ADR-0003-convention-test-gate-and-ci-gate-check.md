---
id: ADR-0003
title: Enforce tests with a tests/<name>/ convention check and one required ci-gate job
status: accepted
date: 2026-11-29
deciders: [jplimack]
project: github
repos: [github]
governs: [Makefile, tests, .github/workflows/ci.yaml]
supersedes: []
superseded_by: []
builds_on: []
conflicts_with: []
relates_to: []
decided_in: []
constrains: []
implemented_by: []
enforced_by: []
review_by: ""
waivers: []
---

## Context
Every workflow and action must have a test before a PR merges. A policy that depends on remembering is not a gate.

## Decision
Each reusable workflow and action has `tests/<name>/`. `make check-tests` fails when one is missing. One aggregate `ci-gate` job is the only required status check in a branch ruleset.

## Alternatives considered
- Listing each test job as a required check — not chosen; the ruleset needs an edit per workflow and a forgotten test is invisible.
- Review-only policy — not chosen; not enforced.

## Consequences
A small script to maintain. New workflows are covered automatically once `ci-gate` aggregates all test jobs.

## Premises
- P1. A ruleset can require a single aggregate job — evidence: assumption.

## Constraints
- C1. Every workflow/action has `tests/<name>/` — enforced by: scripts/check-tests.sh (make check-tests).
- C2. `ci-gate` fails if any test job fails or is skipped — enforced by: the ci-gate job in ci.yaml (unverified until its first run on GitHub).

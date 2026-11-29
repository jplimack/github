---
id: ADR-0002
title: Reusable workflows take a runs-on input defaulting to ubuntu-latest
status: accepted
date: 2026-11-29
deciders: [jplimack]
project: github
repos: [github]
governs: [.github/workflows]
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
Ubicloud runners (`ubicloud-standard-2`) exist only for accounts with the Ubicloud app installed, so a caller outside the owner's account may not have them. Private repos have a small `ubuntu-latest` minute quota; public repos do not. Assumption: the free quota is too low for the owner's private repos.

## Decision
Every reusable workflow exposes a `runs-on` string input, default `ubuntu-latest`. Callers choose their runner. This repository's own CI hardcodes `ubicloud-standard-2`.

## Alternatives considered
- Hardcode `ubicloud-standard-2` in reusable workflows — breaks for callers without Ubicloud.
- `runs-on` input defaulting to `ubicloud-standard-2` — not chosen; the owner prefers a safe default and caller override.

## Consequences
Each workflow is tested on more than one runner label. A single string input cannot express a label set without extra parsing.

## Premises
- P1. Ubicloud runners need the Ubicloud app on the calling account — evidence: assumption.

## Constraints
- C1. No reusable workflow hardcodes a runner — enforced by: scripts/check-policy.sh (make check-policy).

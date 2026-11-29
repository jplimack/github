---
id: D-005
title: Apply a branch ruleset on main that requires only ci-gate and PR-only merges
type: approval
state: answered
answer: "Done 2026-11-29: ruleset main (id 28350784) requires a PR and ci-gate, blocks force-push and deletion"
who: user
blocks: [T-0005]
---

## Question
Apply a branch ruleset on main that requires only ci-gate and PR-only merges

## Options
- A. Apply it after ci-gate has run once, so the check name exists.

## Recommendation
A.

## What it blocks
Tasks T-0005.

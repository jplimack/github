---
id: ADR-0005
title: Pipelines are reusable workflows; shared steps are composite actions reached by checking out this repo at job.workflow_sha
status: proposed
date: 2026-11-29
deciders: []
project: github
repos: [github]
governs: [.github/workflows, .github/actions]
supersedes: []
superseded_by: []
builds_on: [ADR-0004]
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
A reusable workflow cannot safely call a sibling composite action: `uses: ./...` resolves against the caller's repository, and a pinned tag reference mixes versions. GitHub added `job.workflow_repository` and `job.workflow_sha` so a reusable workflow can identify its own source.

## Decision
Reusable workflows are the pipelines and the L3 trust boundary. Composite actions are language-agnostic steps. A reusable workflow checks out this repository at `job.workflow_sha` and uses its actions and scripts from that checkout.

## Alternatives considered
- Inline every step in each workflow — not chosen; violates DRY.
- Reference sibling actions by `@v1` — not chosen; mixed versions.
- Release-please-bumped pins — not recorded.

## Consequences
Every pipeline starts with a checkout step of its own source. Not available on GitHub Enterprise Server.

## Premises
- P1. `job.workflow_sha` is available in reusable workflows on github.com — evidence: GitHub changelog, September 2026.
- P2. Nested `./.github/workflows/x.yaml` calls resolve from the same repo and commit — evidence: assumption (spike S-1).

## Constraints
- C1. No composite action is referenced from a reusable workflow by tag — enforced by: unenforced (check-policy extension is a backlog task).

## Spike S-1 result (2026-11-29)
`job.workflow_repository` and `job.workflow_sha` resolve on a real run: `conventional-commits.yaml` checked out `jplimack/github` at `job.workflow_sha` (the pull request's merge commit, run 46310489095) and then ran `./.jp/.github/actions/pr-comment` and `.jp/scripts/validate-commits.sh` from it, on both `ubuntu-latest` and `ubicloud-standard-2`. P1 holds on github.com. Not yet proven: a call from a different repository (the run was a same-repo nested call), and P2 for a call pinned to a tag. actionlint does not know the two properties, so `.github/actionlint.yaml` ignores that one message.

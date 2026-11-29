---
id: ADR-0001
title: Release with release-please and push vX, vX.Y and vX.Y.Z tags using a GitHub App token
status: accepted
date: 2026-11-29
deciders: [jplimack]
project: github
repos: [github]
governs: [release-please-config.json, .github/workflows/release.yaml]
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
Callers should ride a release train (`@v1`) without bumping hashes. Releases must be automatic and derived from conventional commits. Assumption: PRs and tags created with `GITHUB_TOKEN` do not trigger other workflows, so release PRs would never run the required gate.

## Decision
release-please decides versions and cuts releases. After each release a job moves `vX` and `vX.Y` and creates `vX.Y.Z`, using a token minted from a dedicated GitHub App.

## Alternatives considered
- Semver PR labels (the owner's earlier scheme) — not chosen; release-please alone decides versions.
- Fine-grained PAT — not recorded.
- `GITHUB_TOKEN` with a manual close/reopen of the release PR — not recorded.

## Consequences
Requires a GitHub App, with its client id as the variable `APP_CLIENT_ID` and its private key as the secret `APP_PRIVATE_KEY`. PR titles must be conventional commits. Breaking changes must be marked `!` or `BREAKING CHANGE`.

## Premises
- P1. Events created by `GITHUB_TOKEN` do not start workflow runs — evidence: assumption (GitHub documented behaviour, unverified here).

## Constraints
- C1. Each release has `vX`, `vX.Y` and `vX.Y.Z` tags — enforced by: scripts/verify-tags.sh, run in the release workflow after tagging.
- C2. `vX.Y.Z` is never moved or deleted — enforced by: unenforced (scripts/floating-tags.sh only refuses to move vX and vX.Y backwards).

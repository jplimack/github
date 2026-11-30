---
id: ADR-0007
title: Enable GitHub immutable releases so vX.Y.Z tags cannot move
status: accepted
date: 2026-11-29
deciders: [jplimack]
project: github
repos: [github]
governs: [release-please-config.json, .github/workflows/release.yaml]
supersedes: []
superseded_by: []
builds_on: [ADR-0001]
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
ADR-0001 says `vX.Y.Z` is never moved or deleted, but only `floating-tags.sh` guards the floating tags. GitHub immutable releases (generally available October 2025) protect tags of published releases and add release attestations. They apply to new releases only, and assets cannot be added after publishing.

## Decision
Turn on immutable releases for this repository. Floating tags `vX` and `vX.Y` are not releases and keep moving.

## Alternatives considered
- Tag rulesets blocking updates — not recorded.

## Consequences
A failed release creation can burn a tag name. Release assets must be attached before publishing (draft first).

## Premises
- P1. Release-please publishes with no assets today — evidence: release.yaml.

## Constraints
- C1. `vX.Y.Z` never moves — enforced by: GitHub immutable releases, turned on for this repository on 2026-11-29; v2.1.0 was the first immutable release.

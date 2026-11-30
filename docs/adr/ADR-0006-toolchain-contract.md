---
id: ADR-0006
title: Go, Node and Rust pipelines share one contract of stage names and input names
status: accepted
date: 2026-11-29
deciders: [jplimack]
project: github
repos: [github]
governs: [.github/workflows/go-ci.yaml, node-ci.yaml, rust-ci.yaml]
supersedes: []
superseded_by: []
builds_on: [ADR-0005]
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
The owner wants lint, fuzz, test, integration, e2e and more for Go, then the same for Node/TypeScript and Rust, with inputs for everything.

## Decision
Each language has a `<lang>-ci` and a `<lang>-release` reusable workflow. Shared stages use the same input names (`runs-on`, `working-directory`, `lint`, `test`, `fuzz-time`, `integration`, `e2e`, `vuln`); a stage runs when its input is set. Generic steps (scan, SBOM, attest, comments) are shared actions. Changes to a released workflow are additive inputs only until a major version.

## Alternatives considered
- One composite action per language — not chosen; it cannot be the L3 boundary.
- A single polyglot workflow — not recorded.

## Consequences
Adding a language means a thin workflow over shared actions plus language stage scripts.

## Premises
- P1. The three languages share the same stages — evidence: assumption.

## Constraints
- C1. Shared input names are identical across languages — enforced by: unenforced (check-dry extension is a backlog task).

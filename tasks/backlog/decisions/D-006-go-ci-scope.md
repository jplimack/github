---
id: D-006
title: Which jobs does the first reusable workflow, go-ci, contain?
type: decision
state: answered
answer: "A: golangci-lint, go test -race with coverage, govulncheck; Go version from go.mod (assumed from the recommendation)"
who: user
blocks: [T-0009]
---

## Question
Which jobs does the first reusable workflow, go-ci, contain?

## Options
- A. golangci-lint, go test -race with coverage, govulncheck; Go version from go.mod.
- B. A plus build and goreleaser snapshot.
- C. Test only.

## Recommendation
A: small enough to test fully, useful on every Go repo.

## What it blocks
Tasks T-0009.

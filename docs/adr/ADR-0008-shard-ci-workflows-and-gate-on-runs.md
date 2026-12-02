---
id: ADR-0008
title: Shard CI into several workflows and gate on their runs
status: accepted
date: 2026-12-01
deciders: [jplimack]
project: github
repos: [github]
governs: [.github/workflows/ci.yaml, .github/workflows/ci-go.yaml, .github/workflows/ci-node.yaml, .github/workflows/ci-rust.yaml, .github/workflows/ci-supply-chain.yaml, scripts/shard-gate.sh, scripts/check-workflow-budget.sh]
supersedes: []
superseded_by: []
builds_on: [ADR-0003]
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
`ci.yaml` called one test workflow per workflow and action. GitHub counts every reusable workflow a run references, nested calls included, and refuses to start a run above 50 ("too many workflows are referenced"). `main` was at exactly 50, so adding any workflow broke every pull request's CI before a job started.

## Decision
Split CI into top-level workflows by area: `ci.yaml` (repository checks, hygiene workflows and `ci-gate`), `ci-go.yaml`, `ci-node.yaml`, `ci-rust.yaml` and `ci-supply-chain.yaml`. Each has its own `changes` job that runs `scripts/ci-changes.sh` against the shared `ci/areas.tsv` and publishes one `areas` JSON output. `make check-workflow-budget` fails when any entry workflow references more than 40 unique reusable workflows.

`ci-gate` stays one job named `ci-gate` in `ci.yaml`, still the only required check. After checking its own `needs`, it runs `scripts/shard-gate.sh`, which waits until the newest run of every `ci-*.yaml` file for the commit and event has concluded `success`. Any other conclusion fails at once, and a shard still missing at 15 minutes fails the gate.

## Alternatives considered
- Gate with the `wait-for-checks` reusable workflow: not chosen. It reads check runs, so a shard GitHub refuses to start (no check at all) is caught only by a hand-maintained `expect` list after a long timeout; it also waits on every unrelated check; and calling it as a job renames the required check to `ci-gate / ...`.
- Require every shard as its own status check: not chosen; the ruleset needs an edit per shard and a forgotten shard is invisible (ADR-0003).
- Trim tests to stay under 50: not chosen; it removes coverage and the limit returns with the next workflow.
- Trigger shards from `workflow_run`: not chosen; shards would run on the default branch's definition, not the pull request's.

## Consequences
Each shard repeats a small `changes` job (a checkout and one script call). `ci-gate` occupies a runner while it polls the Actions API, one call per poll. Re-running a failed shard job needs a re-run of `ci-gate` as well. A new shard is picked up by the gate from its file name, with no gate edit.

## Premises
- P1. GitHub rejects a run referencing more than 50 reusable workflows, nested included — evidence: run 46783362200 ("total: 52, limit: 50").
- P2. A workflow file GitHub refuses to start produces a run with conclusion `startup_failure` — evidence: GitHub's workflow run API; the gate also fails it by timeout if no run appears.

## Constraints
- C1. No entry workflow references more than 40 reusable workflows — enforced by: scripts/check-workflow-budget.sh (make check-workflow-budget).
- C2. Every `ci-*.yaml` shard must succeed for `ci-gate` to pass — enforced by: scripts/shard-gate.sh, tests/scripts/shard-gate.test.sh.

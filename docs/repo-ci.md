# Repository CI

CI runs only what a change can affect. It is a set of sharded workflows behind one required check, `ci-gate`.

## Workflows

GitHub refuses to start a workflow run that references more than 50 reusable workflows, counting nested calls (`ci → test-x → x`). CI is therefore split into shards, each its own top-level workflow with its own `Detect changes` job. All run on every pull request and every push to `main`, on `ubicloud-standard-2`. [ADR-0008](adr/ADR-0008-shard-ci-workflows-and-gate-on-runs.md) records why.

| Workflow | Runs | Reusable workflows referenced |
|---|---|---|
| [`ci.yaml`](../.github/workflows/ci.yaml) | lint, actionlint, `make check`, `make test`, conventional commits, the Renovate config, the test of [`codeql`](codeql.md) (only when it changes), tests of the repo-hygiene workflows (actionlint, conventional-commits, release-please, pr-labeler, pr-size, pr-comment, api-budget, wait-for-checks, helm-lint, lint), and `ci-gate` | 20 |
| [`ci-go.yaml`](../.github/workflows/ci-go.yaml) | tests of go-ci, go-release, go-module-provenance | 6 |
| [`ci-node.yaml`](../.github/workflows/ci-node.yaml) | tests of node-ci, node-setup, node-release | 5 |
| [`ci-rust.yaml`](../.github/workflows/ci-rust.yaml) | tests of rust-ci, rust-setup, rust-release | 5 |
| [`ci-supply-chain.yaml`](../.github/workflows/ci-supply-chain.yaml) | tests of attest, evidence, verify-attestation(s), oci-publish, homebrew-release, release-artifacts, build-inputs, run-tool, tool-cache, self-checkout, sbom, vuln-scan, scorecard | 18 |

`ci.yaml` also runs [`dependency-review`](dependency-review.md) on every same-repository pull request (`test-dependency-review` is both its test and this repository's own review).

Cheap checks always run. A docs-only PR skips the language and action tests. A push to `main` runs everything. Put a new test job in the shard of its area; start a new `ci-<name>.yaml` (copy a small shard) when a shard nears the budget.

`make check-workflow-budget` (part of `make check`) counts the unique reusable workflows reachable from every entry workflow and fails above 40, so the limit is hit locally and not at GitHub.

## Change detection

[`ci/areas.tsv`](../ci/areas.tsv) maps an area name to a path glob, one line per glob. `scripts/changes.sh <base> <head>` prints `<area>=true|false` for every area and a final `areas={...}` line with the same facts as one JSON object. Every workflow's `changes` job runs the [`changes`](changes.md) action, which runs [`scripts/ci-changes.sh`](../scripts/ci-changes.sh) to pick the base and head from the event payload, and exposes `areas` as its only output. A job reads its area as `if: fromJSON(needs.changes.outputs.areas).<area>`. A change to the `shared` area (the Makefile, `scripts/**`, `ci.yaml` and the `ci-*.yaml` shards, the area map itself) turns every area on, as does an empty or all-zero base (a new branch) and a push.

To add an area: add lines to `ci/areas.tsv` and give the job the `if:` above in its shard. `make check-tests` fails if no CI job reads an area.

## The gate

`ci-gate` (a job of `ci.yaml`) is the only required status check. It has two steps.

1. [`scripts/ci-gate.sh`](../scripts/ci-gate.sh) over the `needs` of `ci.yaml`'s own jobs: it passes when every job succeeded **or was skipped** and fails on a failed or cancelled job, or when `changes` itself did not succeed (a broken detector cannot make every test look skipped).
2. [`scripts/shard-gate.sh`](../scripts/shard-gate.sh) for the shards. It lists the shard workflows from the checked-out `.github/workflows/ci-*.yaml`, reads the workflow runs for this commit and event in one API call per poll (15 to 60 seconds apart), and decides per shard from the newest run:

| Shard run | Verdict |
|---|---|
| `completed` with conclusion `success` | passes; this includes a shard whose test jobs were all skipped by change detection, because its `changes` job always runs and succeeds |
| `completed` with any other conclusion (`failure`, `cancelled`, `startup_failure`, `skipped` ...) | fails at once |
| no run yet, or not completed | keeps waiting; at 15 minutes the gate fails and names the shards |

A shard that never starts therefore fails the gate instead of hanging or passing: GitHub records a workflow file it refuses to start (the 50-workflow error, a syntax error) as a run with conclusion `startup_failure`, which fails at once, and a shard that produces no run at all is still missing at the timeout. The expected set comes from the files, not from a list in the gate, so adding a shard needs no gate edit and a shard cannot be forgotten. After re-running a failed shard job, re-run `ci-gate` too: it does not wait for later events.

Why not [`wait-for-checks`](wait-for-checks.md): it reads check runs. A shard GitHub refused to start creates no check, so it would be caught only by a hand-maintained `expect` list and a 30 minute timeout, and it also waits on every unrelated check on the commit. The gate needs to be named `ci-gate` for the ruleset, and a reusable-workflow call would rename the check to `ci-gate / ...`.

## Test workflows

Each public workflow or action `<name>` has [`tests/<name>/`](testing.md) and an internal `test-<name>.yaml` (`workflow_call`) that `ci.yaml` or a shard calls. This keeps each CI workflow a thin list. Test workflows may use any runner and are not documented as public workflows.

## Required ruleset

On `main`: require a pull request, require the `ci-gate` status check, block force pushes and deletion.

## Checks that enforce the invariants

| Command | Fails when |
|---|---|
| `make check-tests` | a workflow or action lacks `tests/<name>/` or `test-<name>.yaml`, no CI workflow (`ci.yaml` or a `ci-*.yaml` shard) calls it, or no job reads an area |
| `make check-callers` | a real caller's `with:` block no longer matches a reusable workflow's inputs ([caller canary](caller-canary.md)) |
| `make check-workflow-budget` | a CI workflow references more than 40 unique reusable workflows, nested calls included |
| `make check-policy` | a workflow has no top-level `permissions:`, a third-party `uses:` is not SHA-pinned with a `# vX` comment, or a reusable workflow hardcodes `runs-on` |
| `make check-docs` | a workflow or action has no `docs/<name>.md` or README entry |

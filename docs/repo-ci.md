# Repository CI

[`ci.yaml`](../.github/workflows/ci.yaml) runs on every pull request and every push to `main`, on `ubicloud-standard-2`. It runs only what a change can affect.

## Jobs

| Job | Runs | When |
|---|---|---|
| Detect changes | `scripts/changes.sh` over `ci/areas.tsv` | always |
| Lint | `make lint-shell` | always |
| actionlint | [`actionlint.yaml`](../.github/workflows/actionlint.yaml) with the shared config | always |
| Test actionlint | [`test-actionlint.yaml`](../.github/workflows/test-actionlint.yaml) | `actionlint` area changed |
| Repo checks | `make check` | always |
| Script tests | `make test` | always |
| Conventional commits | [`conventional-commits.yaml`](../.github/workflows/conventional-commits.yaml) | pull requests |
| Renovate config | `make validate-renovate` | `renovate` area changed |
| Test conventional-commits | [`test-conventional-commits.yaml`](../.github/workflows/test-conventional-commits.yaml) | `conventional-commits` area changed |
| Test release-please | [`test-release-please.yaml`](../.github/workflows/test-release-please.yaml) | `release-please` area changed |
| Test go-ci | [`test-go-ci.yaml`](../.github/workflows/test-go-ci.yaml) | `go-ci` area changed |
| Test node-ci | [`test-node-ci.yaml`](../.github/workflows/test-node-ci.yaml) | `node-ci` area changed |
| Test node-setup | [`test-node-setup.yaml`](../.github/workflows/test-node-setup.yaml) | `node-setup` area changed |
| Test api-budget | [`test-api-budget.yaml`](../.github/workflows/test-api-budget.yaml) | `api-budget` area changed |
| Test pr-comment | [`test-pr-comment.yaml`](../.github/workflows/test-pr-comment.yaml) | `pr-comment` area changed |
| Test pr-labeler | [`test-pr-labeler.yaml`](../.github/workflows/test-pr-labeler.yaml) | `pr-labeler` area changed |
| Test run-tool | [`test-run-tool.yaml`](../.github/workflows/test-run-tool.yaml) | `run-tool` area changed |
| Test tool-cache | [`test-tool-cache.yaml`](../.github/workflows/test-tool-cache.yaml) | `tool-cache` area changed |
| `ci-gate` | `scripts/ci-gate.sh` | always |

Cheap checks always run. A docs-only PR skips the language and action tests. A push to `main` runs everything.

## Change detection

[`ci/areas.tsv`](../ci/areas.tsv) maps an area name to a path glob, one line per glob. `scripts/changes.sh <base> <head>` prints `<area>=true|false` for every area. A change to the `shared` area (the Makefile, `scripts/**`, `ci.yaml`, the area map itself) turns every area on, as does an empty or all-zero base (a new branch) and `--all`.

To add an area: add lines to `ci/areas.tsv`, add an `outputs:` entry to the `changes` job, and give the new job `if: needs.changes.outputs.<area> == 'true'`. `make check-tests` fails if an area has no output.

## The gate

`ci-gate` is the only required status check. It passes when every `needs` job succeeded **or was skipped**, and fails on a failed or cancelled job. It also fails when `changes` itself did not succeed, so a broken detector cannot make every test look skipped. Add each new job to its `needs:` list.

## Test workflows

Each public workflow or action `<name>` has [`tests/<name>/`](testing.md) and an internal `test-<name>.yaml` (`workflow_call`) that `ci.yaml` calls. This keeps `ci.yaml` a thin list. Test workflows may use any runner and are not documented as public workflows.

## Required ruleset

On `main`: require a pull request, require the `ci-gate` status check, block force pushes and deletion.

## Checks that enforce the invariants

| Command | Fails when |
|---|---|
| `make check-tests` | a workflow or action lacks `tests/<name>/` or `test-<name>.yaml`, `ci.yaml` never calls it, or an area has no `changes` output |
| `make check-policy` | a workflow has no top-level `permissions:`, a third-party `uses:` is not SHA-pinned with a `# vX` comment, or a reusable workflow hardcodes `runs-on` |
| `make check-docs` | a workflow or action has no `docs/<name>.md` or README entry |

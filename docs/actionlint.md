# actionlint

Reusable workflow: lint GitHub Actions workflows with the official actionlint image (it bundles shellcheck and pyflakes for `run:` blocks), run through [`run-tool`](run-tool.md).

File: [`.github/workflows/actionlint.yaml`](../.github/workflows/actionlint.yaml)

## Usage

```yaml
jobs:
  actionlint:
    uses: jplimack/github/.github/workflows/actionlint.yaml@v1
```

## Inputs, secrets, outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label ([runners](runners.md)). |
| `config` | input | `merged` | `shared`, `local` or `merged`, see below. |
| `local-config-path` | input | `.github/actionlint.yaml` | The caller's config file. |
| `paths` | input | empty | Files to lint, one per line. Empty lints every workflow under `.github/workflows`. |
| `fail-on-findings` | input | `true` | `false` reports through `has-findings` only. |
| `sync-local` | input | `false` | Vendor the merged config into the caller, see below. |
| `token` | secret | none | Needed by `sync-local`. |
| `has-findings` | output | | `true` when actionlint reported findings. |

Permissions: `contents: read`. Findings fail the job, appear as annotations on the changed lines and in the job summary. Any other non-zero exit (image pull failure, bad config) also fails the job and is never reported as findings.

## Config modes

- `shared`: this repository's [`.github/actionlint.yaml`](../.github/actionlint.yaml), read at the SHA the workflow runs from (self-checkout, [ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md)).
- `local`: the caller's file. It must exist.
- `merged` (default): shared deep-merged with local by [`scripts/actionlint-config.sh`](../scripts/actionlint-config.sh) at run time. Maps merge by key, lists (runner labels, ignore patterns) are concatenated without duplicates. Nothing is copied into the caller's repo. A missing local file means shared alone. The script needs `yq` v4 (mikefarah), which GitHub-hosted Ubuntu runners include.

## Vendoring with `sync-local`

With `sync-local: true` on the default branch, a second job writes the merged config to `local-config-path` and opens or updates the pull request `chore/sync-actionlint-config` with [`peter-evans/create-pull-request`](https://github.com/peter-evans/create-pull-request). Merging is idempotent. Removals from the shared config do not propagate, because local content is kept. The `token` secret must be able to push branches and open pull requests in the caller's repository: pull requests made with `GITHUB_TOKEN` do not trigger CI.

## This repository

[`ci.yaml`](../.github/workflows/ci.yaml) calls this workflow with `config: shared`. `make lint` still runs `actionlint` locally against the same `.github/actionlint.yaml`, so there is one config; CI's `Lint` job runs only `make lint-shell`.

## How it is tested

`tests/actionlint/test.sh` covers the config resolver (every mode, list union, idempotence) and the annotation converter. [`test-actionlint.yaml`](../.github/workflows/test-actionlint.yaml) runs the real workflow on fixtures: a clean file passes, a broken file is reported, and a custom runner label is a finding under `shared` but accepted under `local` and `merged`. The `sync-local` job needs a token and is not exercised in CI.

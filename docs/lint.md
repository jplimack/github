# lint

Reusable workflow: run several linters in parallel, each from an official container image pinned by digest (see [run-tool](run-tool.md)).

File: [`.github/workflows/lint.yaml`](../.github/workflows/lint.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  lint:
    uses: tx0tx/github/.github/workflows/lint.yaml@v1
    with:
      linters: shellcheck,shfmt,yamllint
      changed-only: true
      config-paths: |
        yamllint=.yamllint.yaml
```

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `runs-on` | `ubuntu-latest` | Runner label for every job. See [runners](runners.md). |
| `linters` | all of them | Comma list from `shellcheck`, `shfmt`, `yamllint`, `hadolint`, `markdownlint`, `gitleaks`, `editorconfig-checker`. |
| `working-directory` | `.` | Directory to lint, mounted read-only into the container. |
| `changed-only` | `false` | On pull requests lint only files changed since the base; gitleaks scans only the new commits. |
| `config-paths` | empty | One `linter=path` per line. A linter without a pair uses its defaults. |
| `fail-on-findings` | `true` | `false` reports through the outputs only. |

## Outputs

| Output | Meaning |
|---|---|
| `has-findings` | `true` when any linter reported findings. |

## How it works

A `plan` job turns `linters` into a matrix. Each linter job picks its image, entrypoint and arguments from [`scripts/lint-tool.sh`](../scripts/lint-tool.sh) and its files from [`scripts/lint-files.sh`](../scripts/lint-files.sh), then runs [`run-tool`](run-tool.md). A linter with no matching files is skipped. A tool that exits with its findings code is a finding; any other failure (image pull, crash) fails the job, so infrastructure problems are never reported as findings. A `verdict` job collects the results.

## gitleaks and the `.jp` checkout

The workflow checks this repository out into `.jp` inside the caller's workspace, and `gitleaks dir` scans the whole directory. That checkout holds a leak planted in the test fixtures, so the workflow passes gitleaks a generated config (`.jp/gitleaks-lint.toml`) that extends the caller's own `gitleaks` config, or the defaults when there is none, and allowlists `^\.jp/`, the root of the workspace only: a `.jp` directory of the caller's own further down the tree is still scanned. A caller never needs an allowlist of its own for it. [`test-lint.yaml`](../.github/workflows/test-lint.yaml) runs the scan on a clean workspace with a `.jp` checkout (a control without the config finds the leak, the real arguments find nothing) and keeps the fixture failing its own scan.

## How it is tested

`tests/lint/test.sh` covers the linter table and file selection. [`test-lint.yaml`](../.github/workflows/test-lint.yaml) runs every linter on a clean fixture and must pass, and runs shellcheck on a broken fixture with `fail-on-findings: false`, asserting the findings are reported.

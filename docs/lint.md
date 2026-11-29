# lint

Reusable workflow: run several linters in parallel, each from an official container image pinned by digest (see [run-tool](run-tool.md)).

File: [`.github/workflows/lint.yaml`](../.github/workflows/lint.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  lint:
    uses: jplimack/github/.github/workflows/lint.yaml@v1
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
| `linters-with-findings` | Comma list of those linters. |

## How it works

A `plan` job turns `linters` into a matrix. Each linter job picks its image, entrypoint and arguments from [`scripts/lint-tool.sh`](../scripts/lint-tool.sh) and its files from [`scripts/lint-files.sh`](../scripts/lint-files.sh), then runs [`run-tool`](run-tool.md). A linter with no matching files is skipped. A tool that exits with its findings code is a finding; any other failure (image pull, crash) fails the job, so infrastructure problems are never reported as findings. A `verdict` job collects the results.

## How it is tested

`tests/lint/test.sh` covers the linter table and file selection (31 assertions). [`test-lint.yaml`](../.github/workflows/test-lint.yaml) runs every linter on a clean fixture and must pass, and runs shellcheck on a broken fixture with `fail-on-findings: false`, asserting the findings are reported.

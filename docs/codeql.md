# codeql

Reusable workflow, **opt-in**: nothing in this repository or its other workflows calls it, and a caller pays for the runner minutes of every analysis it adds. Run [CodeQL](https://codeql.github.com) code scanning, one analysis per language, and upload the results to the Security tab.

File: [`.github/workflows/codeql.yaml`](../.github/workflows/codeql.yaml)

## Usage

```yaml
name: CodeQL
on:
  push:
    branches: [main]
  pull_request:
  schedule:
    - cron: '31 5 * * 1'
permissions: {}
jobs:
  codeql:
    permissions:
      contents: read
      security-events: write
      actions: read
    uses: tx0tx/github/.github/workflows/codeql.yaml@v2
    with:
      languages: go, actions
```

## Inputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label ([runners](runners.md)). |
| `languages` | input | required | Comma-separated CodeQL languages, for example `go`, `javascript-typescript`, `actions`, `rust`. Spaces around commas are ignored. Each language is its own job and its own code-scanning category (`/language:<name>`). |
| `build-mode` | input | `none` | `none` or `autobuild`. `actions` always runs with `none`, and `go` always with `autobuild` because CodeQL has no `none` mode for Go. Anything else fails the job. |

Permissions the caller's job must grant: `contents: read`, `security-events: write`, `actions: read`. The workflow holds only `contents: read` at the top level and elevates in its one job.

## Notes

- Do not enable GitHub's default CodeQL setup for the same repository: advanced configurations such as this workflow are rejected while it is on.
- A pull request from a fork has no `security-events: write`, so the upload fails. Skip the job for forks, as this repository's CI does (`github.event.pull_request.head.repo.full_name == github.repository`).
- Two runs of the same language on one commit upload the same category and conflict, so call it once per language set.
- Do not enable GitHub's default setup alongside it, and skip it where code scanning minutes are not wanted.
- A small `plan` job splits `languages` into the matrix (the input reaches the shell through `env:`) and rejects an empty list or a bad `build-mode`.

## How it is tested

[`tests/codeql/test.sh`](../tests/codeql/test.sh) checks the permissions, the matrix and the pins statically. [`test-codeql.yaml`](../.github/workflows/test-codeql.yaml) runs the real workflow on this repository for `actions, go`. [`ci.yaml`](../.github/workflows/ci.yaml) calls it only when `codeql.yaml`, its test, its fixtures or this page change (the `codeql` area), so ordinary pull requests spend no CodeQL minutes.

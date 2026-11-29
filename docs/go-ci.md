# go-ci

Reusable workflow: lint, test and vulnerability-check a Go module.

File: [`.github/workflows/go-ci.yaml`](../.github/workflows/go-ci.yaml)

## Usage

```yaml
name: CI
on: [pull_request]
permissions:
  contents: read
jobs:
  go:
    uses: jplimack/github/.github/workflows/go-ci.yaml@v1
    with:
      runs-on: ubicloud-standard-2 # optional, defaults to ubuntu-latest
```

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `runs-on` | `ubuntu-latest` | Runner label for every job. See [runners](runners.md). |
| `working-directory` | `.` | Directory that holds `go.mod`, relative to the repository root. |
| `golangci-lint-version` | pinned | golangci-lint version. Renovate keeps the default current. |
| `govulncheck-version` | pinned | govulncheck version. Renovate keeps the default current. |

There are no secrets and no outputs.

## Jobs

- **Lint**: `golangci-lint` using your repository's `.golangci.yml` if present.
- **Test**: `go test -race -covermode=atomic -coverprofile=coverage.out ./...`, then prints total coverage.
- **Vulnerability check**: `govulncheck ./...`.

The Go version comes from `go.mod` (the `toolchain` line, else the `go` line). The workflow needs only `contents: read`.

## How it is tested

`tests/go-ci/fixture/` is a tiny Go module. [`ci.yaml`](../.github/workflows/ci.yaml) calls go-ci against it on both `ubuntu-latest` and `ubicloud-standard-2`; the `ci-gate` job fails if either run fails.

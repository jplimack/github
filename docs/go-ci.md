# go-ci

Reusable workflow: lint, test, fuzz, integration-test, e2e-test and vulnerability-check a Go module. Stage and input names follow the [toolchain contract](toolchain-contract.md).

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
      coverage-min: '70'
      fuzz-time: 30s
      integration-tags: integration
      e2e: make e2e
```

With no inputs beyond `runs-on` it behaves as it always has: lint, test and vulnerability check.

## Inputs

Shared inputs (`runs-on`, `working-directory`, `lint`, `test`, `vuln`, `coverage`, `coverage-min`, `test-timeout`, `fuzz-time`, `integration`, `integration-env`, `e2e`, `e2e-env`, `e2e-setup`) are defined in the [toolchain contract](toolchain-contract.md). Go-specific inputs:

| Input | Default | Meaning |
|---|---|---|
| `golangci-lint-version` | pinned | golangci-lint version. Renovate keeps the default current. |
| `golangci-lint-args` | empty | Extra golangci-lint arguments. |
| `govulncheck-version` | pinned | govulncheck version. Renovate keeps the default current. |
| `race` | `true` | Run tests with `-race`. |
| `go-test-flags` | empty | Extra `go test` flags, space separated. |
| `packages` | `./...` | Package patterns for the test stage. |
| `go-versions` | empty | JSON array such as `["1.26","1.27"]`; the test stage runs once per version. Empty uses `go.mod`. |
| `fuzz-packages` | `./...` | Package patterns searched for `Fuzz*` targets. |
| `integration-tags` | empty | With `integration` empty, runs `go test -tags <tags>`. |
| `integration-packages` | `./...` | Package patterns for the tagged run. |
| `integration-compose-file` | empty | Docker compose file brought up (`--wait`) before and torn down after the integration stage. |

No secrets.

## Stages

- **Lint**: `golangci-lint` using your `.golangci.yml` if present.
- **Test**: `go test -race -covermode=atomic -coverprofile=coverage.out`, prints total coverage, fails below `coverage-min`.
- **Fuzz**: `go test -fuzz` once per `Fuzz*` target for `fuzz-time`. The Go fuzz cache is restored and saved with `actions/cache`, so the corpus grows across runs.
- **Integration**: your command, or the tagged test run.
- **E2E**: `e2e-setup`, then `e2e`.
- **Vulnerability check**: `govulncheck ./...`.
- **Results**: reports each stage result as an output (`lint-result`, `test-result`, `fuzz-result`, `integration-result`, `e2e-result`, `vuln-result`).

The Go version comes from `go.mod` (the `toolchain` line, else the `go` line). Caching: setup-go caches modules and the build cache, golangci-lint-action caches its analysis, the fuzz corpus has its own cache. Stage logic lives in [`scripts/go-ci-stage.sh`](../scripts/go-ci-stage.sh), checked out from this repo at the workflow's own SHA ([ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md)). The workflow needs only `contents: read`.

## How it is tested

- `tests/go-ci/fixture/` is a passing module with a unit test, a fuzz target, a build-tagged integration test and an `e2e.sh`. `test-go-ci.yaml` runs go-ci on it with defaults on two runners and with every stage on, then checks every `*-result` output is `success`.
- `tests/go-ci/fixture-failing/` fails every stage. `tests/go-ci/stage.test.sh` (part of `make test`) and the `failing-stages` jobs prove each stage exits non-zero on it, and cover `coverage-min`, flags, env and compose-less integration.
- Lint and vuln failure paths are not seeded; they rely on the upstream tools' exit codes.

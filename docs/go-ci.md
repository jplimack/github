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
    uses: tx0tx/github/.github/workflows/go-ci.yaml@v1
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
| `govulncheck-args` | empty | Extra govulncheck arguments, space separated, placed before `./...`. For example `-scan package` for a module whose source govulncheck cannot yet type-check. |
| `vuln-command` | empty | Shell command that replaces govulncheck in the vulnerability stage, for example `make vuln-check` for a project that filters findings through an allowlist file. Its exit code decides the stage. `govulncheck-version` and `govulncheck-args` are then unused. |
| `setup-command` | empty | Shell command run in `working-directory` after checkout and toolchain setup in **every** job (lint, test, fuzz, integration, e2e, vuln), for example `make proto-generate` when the build needs generated code. |
| `coverage-package-min` | empty | Per-package minimums, one `<package regexp>=<percent>` per line; see [Per-package coverage](#per-package-coverage). |
| `test-env` | empty | `KEY=VALUE` lines exported for the test stage, for example `DB_URL=...`. |
| `postgres-image` | empty | For example `postgres:17-alpine`. When set, the test and integration jobs start it on `localhost:5432` and wait until it is ready; see [Postgres](#postgres). |
| `postgres-setup-command` | empty | Shell command run once postgres accepts connections, in the test and integration jobs, for example `compose/initdb/10-app-role.sh`. See [Postgres](#postgres). |
| `postgres-user`, `postgres-password`, `postgres-db` | `postgres` | `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB` of that container. Test credentials, not secrets. |
| `race` | `true` | Run tests with `-race`. |
| `go-test-flags` | empty | Extra `go test` flags, space separated. |
| `packages` | `./...` | Package patterns for the test stage. |
| `go-versions` | empty | JSON array such as `["1.26","1.27"]`; the test stage runs once per version. Empty uses `go.mod`. |
| `fuzz-packages` | `./...` | Package patterns searched for `Fuzz*` targets. |
| `integration-tags` | empty | With `integration` empty, runs `go test -tags <tags>`. |
| `integration-packages` | `./...` | Package patterns for the tagged run. |
| `integration-compose-file` | empty | Docker compose file brought up (`--wait`) before and torn down after the integration stage. |
| `test-format` | `github-actions` | How test output is printed; see [Pretty test output](#pretty-test-output). `plain` keeps raw `go test` output. |
| `test-summary` | `true` | Write a job summary of the run. |
| `test-annotations` | `true` | Annotate failing test lines in the PR diff. |
| `test-reports` | `true` | Upload the JSON and JUnit XML reports as the artifact `go-test-reports-<go version>`. |
| `gotestsum-version` | pinned | [gotestsum](https://github.com/gotestyourself/gotestsum) version. Renovate keeps the default current. |

No secrets.

## Per-package coverage

`coverage-min` gates the module total. `coverage-package-min` gates chosen packages on their own, one rule per line:

```yaml
with:
  coverage-min: '95'
  coverage-package-min: |
    pkg/retry|pkg/backoff|pkg/resilience/(budget|breaker|bulkhead|hedge)=100
    internal/store=90
```

The regexp (extended, anchored at both ends) is matched against each package directory relative to the module root; `.` is the root package. A subpackage is a package of its own: `pkg/retry` does not cover `pkg/retry/sub`. Every matching package must reach the percentage by itself, a package with no statements is skipped, and a rule that matches no package fails, so a typo cannot pass. The rules need `coverage: true`. The logic is [`scripts/go-coverage-gate.sh`](../scripts/go-coverage-gate.sh).

## Postgres

`postgres-image` starts a container with `docker run` on `localhost:5432` in the test and integration jobs, then waits on `pg_isready` over TCP. Point the tests at it with `test-env` (and `integration-env`):

```yaml
with:
  setup-command: make proto-generate
  postgres-image: postgres:17-alpine
  postgres-user: app
  postgres-password: app
  postgres-db: app
  test-env: |
    DB_URL=postgres://app:app@localhost:5432/app?sslmode=disable
```

`postgres-setup-command` runs once the container is ready, in the same two jobs, in `working-directory`. The container's `POSTGRES_USER`, `POSTGRES_PASSWORD` and `POSTGRES_DB`, and the libpq variables `PGHOST`, `PGPORT`, `PGUSER`, `PGPASSWORD` and `PGDATABASE`, point at it, and `test-env` (`integration-env` in the integration job) is exported on top, so a script written for `docker-entrypoint-initdb.d` runs unchanged:

```yaml
with:
  postgres-image: postgres:17-alpine
  postgres-setup-command: compose/initdb/10-app-role.sh   # needs psql on the runner
  test-env: |
    CHARLOTTE_DB_APP_PASSWORD=app
```

A failing command fails the job. It needs a runner with Docker (GitHub-hosted Ubuntu and Ubicloud have it).

## Pretty test output

The test stage runs through [gotestsum](https://github.com/gotestyourself/gotestsum) instead of raw `go test`, so output is readable and the run leaves machine-readable reports. Three layers:

1. **The log.** `test-format: github-actions` (the default) groups each failing test into a collapsible block in the Actions log and prints a one-line result per package with its coverage. Other formats: `testname`, `pkgname`, `pkgname-and-test-fails`, `testdox` (readable sentences, nicest for local runs), `standard-verbose`, `standard-quiet`, `dots` and `dots-v2`. `plain` skips gotestsum entirely.
2. **The job summary.** A markdown report on the run page: totals, a per-package table with result, time and coverage, every failing test's output in a collapsible block (a failing subtest replaces its parent), packages that failed to build or run, and the slowest tests.
3. **Annotations.** Each `file.go:12:` line a failing test prints becomes an inline error on that line of the pull request diff, with the test name as the title. Paths are made repository-relative from `working-directory`.

The JSON event stream and JUnit XML are written to `.go-ci-reports/` and uploaded as an artifact, so other tools (test dashboards, flaky-test trackers) can read them. All of this is on by default and each part has an input to turn it off. A failing test still fails the job.

The summary and annotations come from [`scripts/go-test-summary.sh`](../scripts/go-test-summary.sh), which turns `go test -json` into markdown and `::error` commands and can be run on any recorded run.

## Fuzz failures

When the fuzz stage fails, any inputs Go wrote under `testdata/fuzz` are uploaded as the artifact `fuzz-failures` (14 days). The fuzz job allows 120 minutes, since fuzzing time scales with the number of targets. Download them and commit them: they then run as regression cases in every ordinary `go test`.

## Stages

- **Lint**: `golangci-lint` using your `.golangci.yml` if present.
- **Test**: `go test -race -covermode=atomic -coverprofile=coverage.out`, prints total coverage, fails below `coverage-min`.
- **Fuzz**: `go test -fuzz` once per `Fuzz*` target for `fuzz-time`. The Go fuzz cache is restored with the newest entry for the same `go.sum` and saved under a key made from the corpus content (`corpus-digest` in `go-ci-stage.sh`), so the corpus grows across runs and a run that finds nothing new writes no cache entry.
- **Integration**: your command, or the tagged test run.
- **E2E**: `e2e-setup`, then `e2e`.
- **Vulnerability check**: `govulncheck ./...`.
- **Results**: reports each stage result as an output (`lint-result`, `test-result`, `fuzz-result`, `integration-result`, `e2e-result`, `vuln-result`).

The Go version comes from `go.mod` (the `toolchain` line, else the `go` line). Caching: setup-go caches modules and the build cache, golangci-lint-action caches its analysis, the fuzz corpus has its own cache. Stage logic lives in [`scripts/go-ci-stage.sh`](../scripts/go-ci-stage.sh), checked out from this repo at the workflow's own SHA ([ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md)). The workflow needs only `contents: read`.

## How it is tested

- `tests/go-ci/fixture/` is a passing module with a unit test, a fuzz target, a build-tagged integration test and an `e2e.sh`. `test-go-ci.yaml` runs go-ci on it with defaults on two runners and with every stage on, then checks every `*-result` output is `success`.
- `tests/go-ci/fixture-failing/` fails every stage. `tests/go-ci/stage.test.sh` (including the pretty-output behavior) (part of `make test`) and the `failing-stages` jobs prove each stage exits non-zero on it, and cover `coverage-min`, flags, env and compose-less integration.
- `tests/go-ci/summary.test.sh` (35 assertions) tests the summary and annotation script against recorded `go test -json` output from both fixtures plus synthetic edge cases: build failures, skips, slow tests, subdirectory modules, noise lines and message escaping.
- `tests/go-ci/coverage-gate.test.sh` covers the per-package rules; `stage.test.sh` covers `test-env` and `postgres` (with a fake `docker`). The `setup-coverage-postgres` job of `test-go-ci.yaml` runs `setup-command`, `coverage-package-min`, `govulncheck-args` and a real postgres container.
- Lint and vuln failure paths are not seeded; they rely on the upstream tools' exit codes.

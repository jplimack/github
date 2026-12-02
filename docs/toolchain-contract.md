# Toolchain contract

Go, Node/TypeScript and Rust pipelines share one set of stage names and input names ([ADR-0006](adr/ADR-0006-toolchain-contract.md)). A stage exists in a language only when it makes sense there, but when it exists it uses these names. This page is the single description; the language pages link here.

| Page | Language |
|---|---|
| [go-ci](go-ci.md) | Go |
| [node-ci](node-ci.md) | Node and TypeScript |
| [rust-ci](rust-ci.md) | Rust |

## Stages

| Stage | Meaning | Enabled by |
|---|---|---|
| `lint` | Linter for the language | on by default (boolean `lint`) |
| `test` | Unit tests, optional coverage | on by default (boolean `test`) |
| `fuzz` | Fuzzing for a fixed time | `fuzz-time` set |
| `integration` | Tests that need more than the unit environment | `integration` command (or a language selector such as Go `integration-tags`) set |
| `e2e` | End-to-end command against the built program | `e2e` command set |
| `vuln` | Dependency vulnerability check (`govulncheck`, package manager audit, `cargo audit`) | on by default (boolean `vuln`) |
| `typecheck` | Type check (Node/TypeScript only) | on by default; skipped when the project has nothing to run |
| `build` | Build (Node and Rust) | on by default; skipped when the project has nothing to run |

Every stage is its own parallel job. Stages that are off are skipped, so `ci-gate`-style callers treat skipped as fine.

## Inputs

| Input | Type | Default | Meaning |
|---|---|---|---|
| `runs-on` | string | `ubuntu-latest` | Runner label for every job |
| `working-directory` | string | `.` | Project directory relative to the repository root |
| `lint` / `test` / `vuln` | boolean | `true` | Turn the stage off with `false` |
| `test-timeout` | string | empty | Per-run test timeout, for example `10m` (Go) |
| `coverage` | boolean | `true` | Collect and print coverage |
| `coverage-min` | string | empty | Minimum total coverage in percent; empty means no threshold (Go, Rust; Node leaves thresholds to the test runner) |
| `fuzz-time` | string | empty | Fuzzing time per target, for example `30s`; empty skips the stage |
| `integration` | string | empty | Shell command; empty skips the stage unless a language selector is set |
| `integration-env` / `e2e-env` | string | empty | Environment for the stage, one `KEY=VALUE` per line |
| `e2e` | string | empty | Shell command; empty skips the stage |
| `e2e-setup` | string | empty | Shell command run before `e2e` |
| `setup-command` | string | empty | Shell command run after checkout and toolchain setup, before any build, test or lint, for example `make proto-generate` when the build needs generated code. Runs under `bash -euo pipefail`, so any failing part fails the job. Where: every job of [go-ci](go-ci.md), every build job of [go-release](go-release.md) (both in `working-directory`), and [oci-publish](oci-publish.md) (from the repository root, before anything is built or pushed) |

Language-specific inputs (Go `go-test-flags`, `packages`, `go-versions`) are documented on the language page.

## Outputs

One output per stage, `<stage>-result`: `success`, `failure`, `cancelled` or `skipped`.

## Rules

- Commands in inputs run through `bash -c` and come from the caller; never pass untrusted text.
- Values reach scripts through `env:`; no `${{ }}` inside `run:`.
- Adding an input to a released workflow is additive only (optional, default keeps behavior).
- CI jobs cache dependencies; release jobs restore no caches ([SLSA rules](../.claude/rules/slsa.md)).

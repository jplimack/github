# node-ci

Reusable workflow: lint, typecheck, test, integration-test, e2e-test, audit and build a Node or TypeScript project with npm, pnpm or yarn. Stage and input names follow the [toolchain contract](toolchain-contract.md).

File: [`.github/workflows/node-ci.yaml`](../.github/workflows/node-ci.yaml)

## Usage

```yaml
name: CI
on: [pull_request]
permissions:
  contents: read
jobs:
  node:
    uses: jplimack/github/.github/workflows/node-ci.yaml@v1
    with:
      runs-on: ubicloud-standard-2 # optional, defaults to ubuntu-latest
      e2e: npm run e2e
      playwright-browsers: chromium
```

## Inputs

Shared inputs (`runs-on`, `working-directory`, `lint`, `test`, `vuln`, `coverage`, `integration`, `integration-env`, `e2e`, `e2e-env`, `e2e-setup`) are defined in the [toolchain contract](toolchain-contract.md). Node-specific inputs:

| Input | Default | Meaning |
|---|---|---|
| `package-manager` | `auto` | `npm`, `pnpm` or `yarn`. Auto reads the `packageManager` field, then the lockfile, else npm. |
| `node-version` | empty | Empty reads `.nvmrc`, `.node-version`, then `package.json` `engines.node`, else the latest LTS. |
| `node-versions` | empty | JSON array such as `["22","24"]`; the test stage runs once per version. |
| `lint-command` | empty | Empty runs the `lint` script, and skips the stage when there is none. |
| `typecheck` / `typecheck-command` | `true` / empty | Empty runs the `typecheck` script, else `tsc --noEmit` when `tsconfig.json` exists, else skips. |
| `test-command` | empty | Empty runs the `test` script. With `coverage: true` a `test:coverage` script is preferred. |
| `playwright-browsers` | empty | Space separated browsers, for example `chromium`. Installed with `--with-deps` before e2e; `~/.cache/ms-playwright` is cached with [tool-cache](tool-cache.md) (saved only on the default branch). |
| `audit-level` | `high` | Lowest severity that fails the vulnerability stage. |
| `build` / `build-command` | `true` / empty | Empty runs the `build` script, and skips the stage when there is none. |

`coverage-min` and `test-timeout` do not exist here: coverage thresholds and timeouts belong to the test runner's own config. No secrets.

## Stages and outputs

Parallel jobs: lint, typecheck, test, integration, e2e, vulnerability check (`npm audit`, `pnpm audit`, `yarn audit`) and build. The `results` job exposes `lint-result`, `typecheck-result`, `test-result`, `integration-result`, `e2e-result`, `vuln-result` and `build-result`.

Every job uses the [node-setup](node-setup.md) action, so dependencies come from the lockfile (`npm ci`, `pnpm install --frozen-lockfile`, `yarn install --frozen-lockfile` or `--immutable`) and the package manager store is cached by setup-node. Stage logic lives in [`scripts/node-ci-stage.sh`](../scripts/node-ci-stage.sh), checked out at the workflow's own SHA ([ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md)). Only `contents: read` is needed.

## How it is tested

- `tests/node-ci/fixture/` is a small TypeScript project (npm, `.nvmrc`) with unit and integration tests, lint, typecheck, build and an `e2e.sh`. `tests/node-ci/fixture-pnpm/` covers pnpm auto-detection.
- `test-node-ci.yaml` runs the workflow with defaults on two runners, with every stage on (checking each `*-result` is `success`), and on the pnpm project.
- `tests/node-ci/fixture-failing/` fails every stage. `tests/node-ci/stage.test.sh` (part of `make test`) and the `failing-stages` jobs prove a failing stage exits non-zero; the shell test also covers command overrides and skipped stages.
- Not seeded: a failing audit (it depends on the live advisory database).

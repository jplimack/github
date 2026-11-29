# node-setup

Composite action: detect the package manager and Node version of a project, set Node up with the package manager cache, and install dependencies from the lockfile. [node-ci](node-ci.md) uses it in every job; release workflows will reuse it.

File: [`.github/actions/node-setup`](../.github/actions/node-setup/action.yml)

## Usage

```yaml
steps:
  - uses: actions/checkout@<sha>
  - uses: jplimack/github/.github/actions/node-setup@v1
    with:
      working-directory: web
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `working-directory` | input | `.` | Directory that holds `package.json`. |
| `package-manager` | input | `auto` | `npm`, `pnpm`, `yarn` or `auto`. |
| `node-version` | input | empty | Empty reads `.nvmrc`, `.node-version`, `package.json` `engines.node`, else the latest LTS. |
| `cache` | input | `true` | Cache the package manager store. Turn off for release builds ([SLSA rules](../.claude/rules/slsa.md)). |
| `package-manager` | output | | The manager that was detected or requested. |

## How it works

[`node-setup.sh`](../.github/actions/node-setup/node-setup.sh) detects (the `packageManager` field wins over the lockfile, pnpm over yarn over npm), prepares the manager (pnpm installed globally at the `packageManager` version or a pinned default; corepack for others that declare one), then installs from the lockfile after `actions/setup-node`.

## How it is tested

`tests/node-setup/detect.test.sh` covers detection rules and the unsupported-manager error. `test-node-setup.yaml` runs the real action on the npm and pnpm fixtures on two runners and checks the manager and Node version.

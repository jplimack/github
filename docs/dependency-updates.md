# Dependency updates

[Renovate](https://docs.renovatebot.com) keeps this repository's pins current, using the hosted Mend Renovate GitHub App, [`renovate.json`](../renovate.json) and the shared preset [`default.json`](../default.json) it extends.

- Third-party actions are pinned by commit SHA with a `# vX.Y.Z` comment (`helpers:pinGitHubActionDigests`). Renovate bumps both together.
- The default versions of `golangci-lint` and `govulncheck` in `go-ci.yaml` are bumped through a regex manager that reads the `# renovate:` comments beside them.
- Tool images in [`tools/images.lock`](../tools/images.lock) are bumped (digest and tag together) through a second regex manager that reads the `# renovate:` marker on each line. See [run-tool](run-tool.md).
- Update PRs use `chore(deps):` titles and the `dependencies` label, and must pass `ci-gate` like any other PR.

`make validate-renovate` checks both files; CI runs it.

## The shared preset for callers

[`default.json`](../default.json) holds the rules every repository shares: `config:recommended`, actions pinned by digest, `chore(deps):` titles and the `dependencies` label. Go follows the org policy: the `toolchain` line in `go.mod` takes every patch release at once but moves to a new minor only from its second patch (`go1.N.2`), and the `go` line stays at `1.N.0` and is moved by hand with it. The preset also disables updates of `tx0tx/github` itself: callers stay on the floating major tag (`@v2`) and must never be pinned to a digest or bumped. A caller extends it on the release train and adds its own managers and rules:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>tx0tx/github#v2"]
}
```

This repository extends the same preset (`local>tx0tx/github`) and adds the managers above. Callers that still extend `github>tx0tx/github:renovate#v2` keep working, because that file extends the preset (read from the default branch), but they should move to `github>tx0tx/github#v2`.

## The Go preset

[`go.json`](../go.json) is a second preset for Go repositories, so they extend it instead of copying it:

```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["github>tx0tx/github#v2", "github>tx0tx/github:go#v2"]
}
```

- `postUpdateOptions: ["gomodTidy"]` runs `go mod tidy` after every Go module update, so the PR's `go.sum` is complete.
- A regex manager for **Makefiles** (`Makefile`, `*.mk`): a `# renovate: datasource=<ds> depName=<name>` comment on the line above a `NAME ?= value` (or `:=`, `=`) assignment, for example `# renovate: datasource=github-releases depName=golangci/golangci-lint` above `GOLANGCI_LINT_VERSION ?= v2.15.0`.
- A regex manager for **workflows** that pass `golangci-lint-version` or `govulncheck-version` to [go-ci](go-ci.md): `golangci-lint-version: v2.15.0 # renovate: datasource=github-releases depName=golangci/golangci-lint`.

`tests/renovate/go-preset.test.sh` checks both expressions against lines like these, and `make validate-renovate` validates the file with the pinned Renovate.

# tx0tx/github

[![CI](https://github.com/tx0tx/github/actions/workflows/ci.yaml/badge.svg)](https://github.com/tx0tx/github/actions/workflows/ci.yaml)
[![Release](https://img.shields.io/github/v/release/tx0tx/github?filter=v*&sort=semver)](https://github.com/tx0tx/github/releases)
[![License](https://img.shields.io/github/license/tx0tx/github)](LICENSE)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/tx0tx/github/badge)](https://scorecard.dev/viewer/?uri=github.com/tx0tx/github)

Reusable GitHub Actions workflows and composite actions. Call them from any repository and stay on a release train such as `@v1`: no hashes to bump.

```yaml
jobs:
  go:
    uses: tx0tx/github/.github/workflows/go-ci.yaml@v1
```

## Documentation index

### Workflows and actions

| Name | Kind | Docs |
|---|---|---|
| actionlint | Reusable workflow | [docs/actionlint.md](docs/actionlint.md) |
| api-budget | Composite action | [docs/api-budget.md](docs/api-budget.md) |
| changes | Composite action | [docs/changes.md](docs/changes.md) |
| codeql | Reusable workflow | [docs/codeql.md](docs/codeql.md) |
| conventional-commits | Reusable workflow | [docs/conventional-commits.md](docs/conventional-commits.md) |
| dependency-review | Reusable workflow | [docs/dependency-review.md](docs/dependency-review.md) |
| release-please | Reusable workflow | [docs/release-please.md](docs/release-please.md) |
| go-ci | Reusable workflow | [docs/go-ci.md](docs/go-ci.md) |
| node-ci | Reusable workflow | [docs/node-ci.md](docs/node-ci.md) |
| node-setup | Composite action | [docs/node-setup.md](docs/node-setup.md) |
| pr-comment | Composite action | [docs/pr-comment.md](docs/pr-comment.md) |
| lint | Reusable workflow | [docs/lint.md](docs/lint.md) |
| go-release | Reusable workflow | [docs/go-release.md](docs/go-release.md) |
| go-module-provenance | Reusable workflow | [docs/go-module-provenance.md](docs/go-module-provenance.md) |
| node-release | Reusable workflow | [docs/node-release.md](docs/node-release.md) |
| rust-release | Reusable workflow | [docs/rust-release.md](docs/rust-release.md) |
| release-artifacts | Composite action | [docs/release-artifacts.md](docs/release-artifacts.md) |
| oci-publish | Reusable workflow | [docs/oci-publish.md](docs/oci-publish.md) |
| homebrew-release | Reusable workflow | [docs/homebrew-release.md](docs/homebrew-release.md) |
| pr-size | Reusable workflow | [docs/pr-size.md](docs/pr-size.md) |
| wait-for-checks | Reusable workflow | [docs/wait-for-checks.md](docs/wait-for-checks.md) |
| helm-lint | Reusable workflow | [docs/helm-lint.md](docs/helm-lint.md) |
| rust-ci | Reusable workflow | [docs/rust-ci.md](docs/rust-ci.md) |
| rust-setup | Composite action | [docs/rust-setup.md](docs/rust-setup.md) |
| build-inputs | Composite action | [docs/build-inputs.md](docs/build-inputs.md) |
| attest | Composite action | [docs/attest.md](docs/attest.md) |
| evidence | Composite action | [docs/evidence.md](docs/evidence.md) |
| verify-attestation | Composite action | [docs/verify-attestation.md](docs/verify-attestation.md) |
| verify-attestations | Reusable workflow | [docs/verify-attestations.md](docs/verify-attestations.md) |
| pr-labeler | Reusable workflow | [docs/pr-labeler.md](docs/pr-labeler.md) |
| run-tool | Composite action | [docs/run-tool.md](docs/run-tool.md) |
| tool-cache | Composite action | [docs/tool-cache.md](docs/tool-cache.md) |
| sbom | Composite action | [docs/sbom.md](docs/sbom.md) |
| self-checkout | Composite action | [docs/self-checkout.md](docs/self-checkout.md) |
| vuln-scan | Composite action | [docs/vuln-scan.md](docs/vuln-scan.md) |
| scorecard | Reusable workflow | [docs/scorecard.md](docs/scorecard.md) |

### Project

| Topic | Docs |
|---|---|
| Toolchain contract (shared stage and input names) | [docs/toolchain-contract.md](docs/toolchain-contract.md) |
| Runners and the `runs-on` input | [docs/runners.md](docs/runners.md) |
| Repository CI and the `ci-gate` check | [docs/repo-ci.md](docs/repo-ci.md) |
| Caller canary: real callers' inputs checked against the workflows | [docs/caller-canary.md](docs/caller-canary.md) |
| Testing every workflow and action | [docs/testing.md](docs/testing.md) |
| Dependency updates | [docs/dependency-updates.md](docs/dependency-updates.md) |
| Verifying attestations | [docs/verifying.md](docs/verifying.md) |
| Architecture decisions | [docs/adr/](docs/adr/README.md) |

## Versioning

Every release publishes three tags:

| Reference | Meaning |
|---|---|
| `@v1` | latest `1.x.y`: new features and fixes, never breaking changes |
| `@v1.2` | latest `1.2.y`: fixes only |
| `@v1.2.3` | exactly this release |

Breaking changes (a removed or renamed workflow, action, input, output or secret, or a changed default) ship in a new major version. See [release process](docs/release-please.md).

## Runners

Reusable workflows default to `ubuntu-latest`. Pass `runs-on` to choose another runner, for example `ubicloud-standard-2`. See [runners](docs/runners.md).

## Contributing

- Use conventional commit titles for PRs (`feat:`, `fix:`, `feat!:`); releases are generated from them.
- Every workflow and action needs a test, a docs page, and a README entry. `make check` enforces it.
- Run `make lint test check` before pushing; `make help` lists every target.
- Third-party actions are pinned by SHA. Renovate updates them.

## License

[Apache-2.0](LICENSE). See also [NOTICE](NOTICE).

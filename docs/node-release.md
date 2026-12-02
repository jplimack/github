# node-release

Reusable workflow: pack an npm package or a whole pnpm workspace, sign and verify the tarballs with [release-artifacts](release-artifacts.md), and optionally publish those same files to npm or GitHub Packages.

File: [`.github/workflows/node-release.yaml`](../.github/workflows/node-release.yaml)

## Usage

```yaml
jobs:
  release:
    permissions:
      contents: write
      id-token: write
      attestations: write
      pull-requests: read
      checks: read
      statuses: read
      packages: write   # only used to publish to GitHub Packages, but required of every caller
    uses: tx0tx/github/.github/workflows/node-release.yaml@v2
    with:
      publish: true
    secrets:
      npm-token: ${{ secrets.NPM_TOKEN }}   # omit with npm trusted publishing
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on`, `working-directory`, `package-manager`, `node-version` | input | as [node-ci](node-ci.md) | Project and toolchain, through [node-setup](node-setup.md) with its cache off. |
| `pack-command` | input | empty | Shell command, run in `working-directory` after the install, that builds and packs. Empty runs `npm pack` for the package there. |
| `tarball-dir` | input | `dist` | Where `pack-command` leaves its `*.tgz`, relative to `working-directory`. Only those files are signed and published. |
| `publish`, `registry`, `access` | input | `false`, npmjs, `public` | Publish every signed tarball after signing and verifying. An empty `access` leaves the flag out. |
| `provenance` | input | `true` | Add npm's own `--provenance`. GitHub Packages rejects it: set `false` there. |
| `npm-token` | secret | none | Token for publish; omit with npm trusted publishing (OIDC). |
| `tag`, `upload`, `fail-on-severity`, `backends`, `attest-mode` | input | as [go-release](go-release.md) | |
| `dry-run` | input | `false` | Pack, scan, sign and verify without attaching or publishing: `upload` and `publish` are ignored, and signing is the throwaway kind of `attest-mode: test`, so it works on same-repository pull requests. |
| `tarball` | output | | Name of the first signed tarball. |
| `tarballs` | output | | JSON array of every signed tarball's name. |

## A pnpm workspace, built then packed, published to GitHub Packages

```yaml
jobs:
  release:
    permissions:
      contents: write
      id-token: write
      attestations: write
      pull-requests: read
      checks: read
      statuses: read
      packages: write
    uses: tx0tx/github/.github/workflows/node-release.yaml@v2
    with:
      runs-on: ubicloud-standard-2
      pack-command: make pack            # builds, then pnpm pack --pack-destination dist for each package
      tarball-dir: dist
      publish: true
      registry: https://npm.pkg.github.com
      access: ''                         # GitHub Packages does not take --access
      provenance: false                  # GitHub Packages rejects --provenance
      backends: github
    secrets:
      npm-token: ${{ secrets.GITHUB_TOKEN }}
```

The `pack` job runs the command and copies the `*.tgz` of `tarball-dir` byte for byte into an artifact; the `release` job downloads that artifact, signs and verifies exactly those files, and publishes exactly those files, so the bytes on the registry are the bytes that were attested ([`node-release-pack.sh`](../scripts/node-release-pack.sh), [`node-release-publish.sh`](../scripts/node-release-publish.sh)). The command must leave only releasable tarballs in `tarball-dir`. Attestation takes the place of npm provenance on GitHub Packages. `packages: write` is part of the release job's permissions, so every caller must grant it, even one that does not publish.

npm's own provenance is a separate signature from the attestations here; both are produced. Verify as described in [verifying](verifying.md), pinning `tx0tx/github/.github/workflows/node-release.yaml`.

## How it is tested

[`test-node-release.yaml`](../.github/workflows/test-node-release.yaml) packs, signs and verifies the Node fixture package. `tests/node-release/scripts.test.sh` covers packing and publishing with fake `npm` (tarballs copied unchanged, every file published, provenance and access flags, token handling). The `pnpm-pack-command` job runs a pack-command on the pnpm fixture. Publishing itself is not exercised in CI because it needs a real registry credential.

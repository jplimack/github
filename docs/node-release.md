# node-release

Reusable workflow: pack an npm package, sign and verify the tarball with [release-artifacts](release-artifacts.md), and optionally publish it to npm with provenance.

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
    uses: jplimack/github/.github/workflows/node-release.yaml@v1
    with:
      publish: true
    secrets:
      npm-token: ${{ secrets.NPM_TOKEN }}   # omit with npm trusted publishing
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on`, `working-directory`, `package-manager`, `node-version` | input | as [node-ci](node-ci.md) | Project and toolchain, through [node-setup](node-setup.md) with its cache off. |
| `publish`, `registry`, `access` | input | `false`, npmjs, `public` | Run `npm publish --provenance` after signing and verifying. |
| `npm-token` | secret | none | Token for publish; omit with npm trusted publishing (OIDC). |
| `tag`, `upload`, `fail-on-severity`, `backends`, `attest-mode` | input | as [go-release](go-release.md) | |
| `tarball` | output | | Name of the signed tarball. |

npm's own provenance is a separate signature from the attestations here; both are produced. Verify as described in [verifying](verifying.md), pinning `jplimack/github/.github/workflows/node-release.yaml`.

## How it is tested

[`test-node-release.yaml`](../.github/workflows/test-node-release.yaml) packs, signs and verifies the Node fixture package. Publishing is not exercised in CI because it needs a real registry credential.

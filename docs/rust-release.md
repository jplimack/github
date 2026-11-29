# rust-release

Reusable workflow: build a Rust binary for one or more targets, package it, sign and verify the archives with [release-artifacts](release-artifacts.md), and optionally run `cargo publish`.

File: [`.github/workflows/rust-release.yaml`](../.github/workflows/rust-release.yaml)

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
    uses: jplimack/github/.github/workflows/rust-release.yaml@v1
    with:
      binary-name: myapp
      targets: '[{"target":"x86_64-unknown-linux-gnu"},{"target":"aarch64-apple-darwin","runner":"macos-latest"}]'
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner for targets that name none. |
| `working-directory`, `toolchain` | input | `.`, `stable` | Workspace and toolchain, through [rust-setup](rust-setup.md) with its cache off. |
| `binary-name` | input | required | Binary and archive stem. |
| `targets` | input | linux x86_64 | JSON array of `{"target","runner"}`. A target needs a runner that can build its triple. |
| `version`, `tag`, `upload` | input | as [go-release](go-release.md) | |
| `publish` | input | `false` | Run `cargo publish --locked` after signing and verifying. |
| `cargo-registry-token` | secret | none | crates.io token for publish. |
| `archives` | output | | Names of the signed archives. |

Builds use `--locked` and no caches. Verify as described in [verifying](verifying.md), pinning `jplimack/github/.github/workflows/rust-release.yaml`.

## How it is tested

`tests/rust-release/package.test.sh` covers packaging (10 assertions). [`test-rust-release.yaml`](../.github/workflows/test-rust-release.yaml) builds, signs and verifies a Linux archive of a fixture binary. Publishing is not exercised in CI because it needs a registry credential.

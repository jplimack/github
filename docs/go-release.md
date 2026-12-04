# go-release

Reusable workflow: cross-compile a Go binary for several targets, package reproducibly, then sign and verify everything with [release-artifacts](release-artifacts.md).

File: [`.github/workflows/go-release.yaml`](../.github/workflows/go-release.yaml)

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
    uses: tx0tx/github/.github/workflows/go-release.yaml@v1
    with:
      binary-name: myapp
      package: ./cmd/myapp
      tag: v1.2.3
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `working-directory` | input | `.` | Directory with `go.mod`. The Go version comes from it. |
| `setup-command` | input | empty | Run in `working-directory` in every build job, after Go is set up and before the build, for example `make proto-generate`. See the [toolchain contract](toolchain-contract.md). |
| `binary-name` | input | required | Binary and archive stem. |
| `package` | input | `.` | Package to build. |
| `version` | input | tag, else commit | Version in the archive names. |
| `targets` | input | linux/amd64, linux/arm64, darwin/amd64, darwin/arm64, windows/amd64 | JSON array of `os/arch`. |
| `ldflags` | input | `-s -w` | Linker flags. |
| `tag`, `upload` | input | empty, `false` | Attach archives and bundles to a release. |
| `dry-run` | input | `false` | Build, scan, sign and verify without attaching anything to a release or publishing: `upload` and `publish` are ignored, and signing is the throwaway kind of `attest-mode: test`, so it works on same-repository pull requests. |
| `fail-on-severity`, `backends`, `signing-path`, `attest-mode` | input | `CRITICAL`, `github,cosign`, `auto`, `production` | See [attest](attest.md); a private repository signs keyless to public Sigstore. |
| `archives` | output | | Names of the signed archives. |

Each call's archives travel between its jobs as artifacts named for the target and `binary-name`, so a caller can run go-release more than once in one workflow as long as the binary names differ.

Builds use `CGO_ENABLED=0`, `-trimpath` and a fixed archive order and timestamp (with GNU tar), and **no caches**: a restored cache could weaken the build's integrity. Verify the result as described in [verifying](verifying.md), pinning `tx0tx/github/.github/workflows/go-release.yaml`.

## How it is tested

`tests/go-release/build.test.sh` covers the build and packaging script with a fake `go` (12 assertions). `setup-command.test.sh` checks that the setup step runs only when the input is set, sits between Go setup and the build, and fails on any failing part of the command (7 assertions). [`test-go-release.yaml`](../.github/workflows/test-go-release.yaml) builds, signs and verifies a Linux and a Windows archive of the Go fixture with no setup command, and a Linux archive of `tests/go-release/fixture`, which compiles only after its `setup-command` has written `generated.go`.

# release-artifacts

Composite action: the shared tail of every release workflow ([go-release](go-release.md), [node-release](node-release.md), [rust-release](rust-release.md)). Given a directory of built files it writes `SHA256SUMS`, produces the SBOM, vulnerability scan, build-inputs and evidence predicates, signs everything with [attest](attest.md), optionally attaches the files to a GitHub release, and verifies every file pinned to the calling workflow and commit.

File: [`.github/actions/release-artifacts`](../.github/actions/release-artifacts/action.yml)

## Requirements

- **Inside a reusable workflow.** The calling workflow is the SLSA Build L3 boundary and the signer identity ([ADR-0004](adr/ADR-0004-attestation-model.md)).
- This repository checked out at `.jp` first (the [self-checkout](self-checkout.md)); the action calls its siblings from there.
- Job permissions: `contents: write` (only needed with `upload`), `id-token: write`, `attestations: write`, `pull-requests: read`, `checks: read`, `statuses: read`.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `dist` | required | Directory of built files. |
| `source` | `.` | Where the SBOM and scan look for lockfiles. |
| `tag`, `upload` | empty, `false` | Attach the files and their `*.sigstore.json` bundles to release `tag`. |
| `mode`, `backends`, `signing-path` | `production`, `github,cosign`, `auto` | See [attest](attest.md). |
| `fail-on-severity` | `CRITICAL` | Scan gate; `none` disables it. |
| `signer-workflow`, `signer-digest` | required | What verification is pinned to: the calling workflow's path and commit. |
| `stages`, `tools` | `build=success`, empty | Test-evidence content. |

## Immutable releases

With GitHub [immutable releases](adr/ADR-0007-immutable-releases.md) on, a published release cannot gain assets. Create the release as a draft (release-please `draft: true`), run the release workflow with `upload: true`, then publish it.

## How it is tested

`tests/release-artifacts/checksums.test.sh` covers the checksum script (9 assertions). [`test-release-artifacts.yaml`](../.github/workflows/test-release-artifacts.yaml) runs the real action on throwaway files in test mode, verifies them, and checks the checksums and cosign bundles exist. The three release workflows' tests run it again end to end.

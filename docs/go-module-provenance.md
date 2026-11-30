# go-module-provenance

Reusable workflow: signed SLSA provenance, review evidence and test evidence for a released **Go module**. The artifact Go users actually get is the module zip the Go module proxy serves, checked against `sum.golang.org`, so that zip is the signed subject: anyone can verify the one they downloaded. The zip and its Sigstore bundles are attached to the GitHub release.

File: [`.github/workflows/go-module-provenance.yaml`](../.github/workflows/go-module-provenance.yaml)

## Usage

```yaml
# .github/workflows/provenance.yml in the module's repository
name: provenance
on:
  workflow_dispatch:
    inputs:
      tag:
        description: Release tag, such as v0.1.0
        required: true
permissions:
  contents: read
jobs:
  attest:
    permissions:
      contents: write
      id-token: write
      attestations: write
      pull-requests: read
      checks: read
      statuses: read
    uses: jplimack/github/.github/workflows/go-module-provenance.yaml@v2
    with:
      tag: ${{ inputs.tag }}
```

Call it from the release workflow with the tag release-please just created (see [release-please](release-please.md): `release-created` and `tag-name`).

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `tag` | input | required | `v0.1.0`, or `pkg/sub/v0.1.0` for a module in a subdirectory. |
| `repository` | input | calling repo | Repository that holds the module. |
| `upload` | input | `true` | Attach the zip and bundles to the release. Needs `contents: write`. |
| `backends`, `attest-mode` | input | `github,cosign`, `production` | See [attest](attest.md). |
| `runs-on` | input | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `name`, `sum` | output | | The zip's file name and its `go.sum` hash. |

## What it does

1. Checks out the module at the tag and this repository at the running SHA ([ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md)).
2. Downloads the proxy's zip for the tag with [`scripts/go-module-zip.sh`](../scripts/go-module-zip.sh), retrying while the proxy fetches a new tag.
3. Collects [review and test evidence](evidence.md), then [signs](attest.md) provenance and the evidence to GitHub and the public Sigstore log.
4. Attaches the zip and its bundles to the release, then verifies everything pinned to this workflow and its commit.

## Why a workflow and not actions in your repo

A repository that requires all actions to be pinned to a full commit SHA rejects the shared composite actions at the floating `@v2`, but accepts a reusable workflow at `@v2`. And the signer is this workflow, which is what SLSA Build L3 needs: the caller cannot change the signing steps. Verify as described in [verifying](verifying.md), pinning `jplimack/github/.github/workflows/go-module-provenance.yaml`.

## How it is tested

`tests/go-module-provenance/zip.test.sh` covers the download script with a fake `go` (19 assertions: root and submodule tags, retries, giving up, refusing branch names and shell characters). [`test-go-module-provenance.yaml`](../.github/workflows/test-go-module-provenance.yaml) attests the real zip of a public module in test mode, without uploading anything.

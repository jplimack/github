# build-inputs

Composite action: record every workflow, composite action, third-party action, tool and base image that goes into a build as a `build-inputs` predicate, each by resolved commit SHA or digest. It is part of the signature of every artifact (see [attestation predicates](attestation-predicates.md) and the SLSA rule).

File: [`.github/actions/build-inputs`](../.github/actions/build-inputs/action.yml)

## Usage

```yaml
steps:
  - uses: actions/checkout@<sha> # vX.Y.Z
    with:
      repository: ${{ job.workflow_repository }}
      ref: ${{ job.workflow_sha }}
      path: .jp
  - id: inputs
    uses: ./.jp/.github/actions/build-inputs
    with:
      tools: |
        go=1.27.4
  - run: echo "${{ steps.inputs.outputs.path }}"
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `root` | input | `.jp` | Checkout of this repository at the running workflow commit. |
| `repository`, `sha` | input | the running workflow's | Repository and commit that `root` is at. |
| `entries` | input | the running workflow | Entry workflows relative to `root`, one per line. |
| `all-workflows` | input | `false` | Record every workflow (release manifests). |
| `tools` | input | empty | `name=version` lines to record. |
| `images` | input | empty | Base images pinned by digest, one per line. |
| `tools-file` | input | run-tool's log | Rows `run-tool` wrote; recorded with the lock file's version. |
| `strict` | input | `true` | Fail when any reference is not a full SHA or digest. |
| `output` | input | `build-inputs.json` | File to write. |
| `path`, `predicate-type`, `unpinned` | output | | The file, its type URI, and the count of unpinned references. |

## How it is tested

`tests/build-inputs/test.sh` (29 assertions) covers resolution, pinning, tool and image recording with a fake fetcher. [`test-build-inputs.yaml`](../.github/workflows/test-build-inputs.yaml) runs the real action on the `lint` workflow and asserts no reference is unpinned and the known actions are recorded.

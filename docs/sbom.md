# sbom

Composite action: write an SPDX or CycloneDX SBOM for a workspace path or a digest-pinned image. It does not sign; the `attest` action signs the file.

File: [`.github/actions/sbom`](../.github/actions/sbom/action.yml)

## Why syft in its official image

The alternative, `anchore/sbom-action`, is a third-party wrapper that downloads syft at run time. The official `ghcr.io/anchore/syft` image is pinned by digest in [`tools/images.lock`](../tools/images.lock), runs with `--cap-drop ALL`, `--read-only`, `no-new-privileges`, a non-root user and the workspace mounted read-only (`scripts/run-tool.sh`, see [run-tool](run-tool.md)), and its digest goes into the `build-inputs` predicate. One pin, no extra action to trust. The publisher does not cosign-sign the image (`verify: none` in the lock; recorded in the run-tool vetting table).

## Usage

```yaml
- id: sbom
  uses: ./.jp/.github/actions/sbom
  with:
    target: dist/app          # path, or registry/name@sha256:...
    format: spdx-json         # or cyclonedx-json
    output: sbom.spdx.json
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `target` | input | required | Workspace path, or image reference pinned by digest. Tags are refused. |
| `format` | input | `spdx-json` | `spdx-json` or `cyclonedx-json`. |
| `output` | input | `sbom.json` | File to write. |
| `path`, `sha256` | output | | The file and its digest. |
| `tool-image`, `tool-version` | output | | Pinned syft image and version, for `build-inputs`. |

Filesystem targets run with `--network none`; image targets use the network and the runner's registry credentials (read-only).

## Permissions

None beyond `contents: read`. For a private image, set `SYFT_REGISTRY_AUTH_AUTHORITY`, `SYFT_REGISTRY_AUTH_USERNAME` and `SYFT_REGISTRY_AUTH_PASSWORD` in the step environment; the script passes them to the container by name (oci-publish does).

## The self-checkout is left out

The shared workflows check this repository out at `.jp` in the caller's workspace. Its fixtures are deliberately vulnerable and are not what the caller ships, so the SBOM of a directory never reads the `.jp` at the root of the target. A `.jp` deeper in the caller's own tree is still included.

## How it is tested

`tests/sbom/test.sh` checks argument validation and the exact container flags with a stand-in for docker. `test-sbom.yaml` runs the real image on a fixture lockfile in both formats.

# verify-attestation

Composite action: verify an artifact's attestations with `gh attestation verify`, pinned to a signer workflow, and enforce policy on what they say. The step fails when anything is not verified.

File: [`.github/actions/verify-attestation`](../.github/actions/verify-attestation/action.yml)

## Usage

```yaml
- uses: tx0tx/github/.github/actions/verify-attestation@v1
  with:
    subject: dist/app.tar.gz            # or oci://ghcr.io/owner/image@sha256:...
    repository: owner/repo
    signer-workflow: tx0tx/github/.github/workflows/oci-publish.yaml
    signer-digest: <commit sha of that workflow>
    predicate-types: |
      https://slsa.dev/provenance/v1
      https://in-toto.io/attestation/vulns/v0.1
    fail-on-severity: HIGH
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `subject` | input | required | A file, or `oci://IMAGE@sha256:DIGEST`. |
| `repository` | input | required | Repository that built the artifact. |
| `signer-workflow` | input | required | `owner/repo/.github/workflows/file.yaml`. |
| `signer-digest` | input | empty | Commit SHA of the signer workflow. Strongly recommended. |
| `predicate-types` | input | provenance | One URI per line; each must be attested. |
| `fail-on-severity` | input | `CRITICAL` | Fail on vulnerability findings at or above this. `NONE` disables. |
| `min-approvals` | input | `0` | Fewest approvals the review evidence must show. |
| `require-pinned-inputs` | input | `false` | Fail if the build inputs are not all pinned. |
| `signing-path` | input | `github-attestation` | `sigstore-keyless-public-rekor` verifies cosign bundles instead (private repositories, see [verifying](verifying.md#private-repositories-keyless-public-sigstore)); cosign must be on `PATH`. The signature, the identity regexp on the signer workflow path, the GitHub OIDC issuer, the repository and the Build Signer Digest (`signer-digest`) are checked, and each evidence statement must name the artifact's digest; provenance is reported as not produced. |
| `bundle-dir` | input | empty | Keyless with an `oci://` subject: the attest action's `bundle-dir`. File bundles are found beside the file. |
| `retries` | input | `0` | Extra attempts ten seconds apart; a fresh attestation can take a moment. |
| `result`, `report` | output | | `verified` or `failed`, and a markdown table. |

## Why pin the signer workflow and SHA

See [verifying](verifying.md): the floating `@v1` tag moves, so it cannot be a verification identity.

## How it is tested

`tests/verify-attestation/verify.test.sh` covers signature and policy logic with a fake `gh` (25 assertions); `keyless.test.sh` the keyless path with a fake `cosign` and real certificates carrying a Build Signer Digest (27). [`test-verify-attestation.yaml`](../.github/workflows/test-verify-attestation.yaml) verifies a real third-party artifact (a GitHub CLI release, which carries SLSA provenance) and proves it fails for another signer and for a predicate that was never attested.

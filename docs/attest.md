# attest

Composite action: sign an artifact's SLSA build provenance and its evidence to GitHub's attestation store and the public Sigstore (Rekor) log.

File: [`.github/actions/attest`](../.github/actions/attest/action.yml)

## Where it may be called

**From a job of a reusable workflow.** SLSA Build L3 needs the signing to happen in a job the caller cannot alter; a composite action inside a caller's own job is L2 at best (see the [SLSA rule](../.claude/rules/slsa.md) and [ADR-0004](adr/ADR-0004-attestation-model.md)). The `*-release` and `oci-publish` workflows call it for you. Callers need `id-token: write` and `attestations: write` (plus `packages: write` for images).

## Where it will sign

[`scripts/attest-guard.sh`](../scripts/attest-guard.sh) runs first and refuses anything else:

| Event | Signs |
|---|---|
| push to the default branch, a tag, a release, a manual run on one of those | yes |
| pull request from the same repository | only with `mode: test`, for throwaway artifacts |
| fork pull request, `pull_request_target`, any other branch | never |

## Usage

```yaml
- id: evidence
  uses: jplimack/github/.github/actions/evidence@v1
- uses: jplimack/github/.github/actions/attest@v1
  with:
    subject-path: dist/app.tar.gz
    sbom-path: sbom.spdx.json
    vuln-path: ${{ steps.scan.outputs.predicate-path }}
    review-path: ${{ steps.evidence.outputs.review-path }}
    test-path: ${{ steps.evidence.outputs.test-path }}
    inputs-path: build-inputs.json
```

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `mode` | `production` | `test` also allows same-repository pull requests. |
| `backends` | `github,cosign` | `github` uses `actions/attest`; `cosign` signs the evidence with public Sigstore keyless signing and stores OCI attestations in the registry. |
| `subject-path` / `subject-name` + `subject-digest` | empty | What to attest: a file or glob, or an image by digest. |
| `image` | empty | `name@sha256:digest` for cosign with a digest subject. A tag is refused. |
| `push-to-registry` | `false` | Push the GitHub attestation to the registry, for images. |
| `provenance` | `true` | SLSA v1 build provenance. |
| `sbom-path`, `vuln-path`, `review-path`, `test-path`, `inputs-path` | empty | Predicate files; an empty one is skipped. Each has a `*-type` input with a default URI. |

Outputs: `provenance-bundle-path` (the Sigstore bundle, for attaching to a release) and `provenance-url`.

SLSA provenance is signed by GitHub; for public repositories that goes through the public Sigstore instance. Rekor entries are public: they disclose the workflow identity, repository, ref and commit.

## How it is tested

`tests/attest/guard.test.sh` covers every row of the table above (14 assertions) and `cosign.test.sh` the cosign calls with a fake `cosign` (12). [`test-attest.yaml`](../.github/workflows/test-attest.yaml) signs a throwaway artifact for real on same-repository PRs and `main`, verifies it with all four predicate types, and proves verification **fails** for a tampered artifact and for the wrong signer.

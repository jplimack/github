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

## Signing path: GitHub store or keyless public Sigstore

GitHub stores attestations for a private repository only on Enterprise Cloud; on the free and Team plans `actions/attest` fails with "Feature not available … upgrade the billing plan, or make this repository public". [`scripts/signing-path.sh`](../scripts/signing-path.sh) therefore picks the path before anything is signed, from `github.event.repository.visibility` (deterministic: `GITHUB_TOKEN` cannot read the billing plan):

| Visibility | Path | What is signed |
|---|---|---|
| public, internal (internal exists only on Enterprise) | `github-attestation` | as before: provenance and evidence to GitHub's store, evidence also with cosign (`backends`). |
| private | `sigstore-keyless-public-rekor` | the artifact itself (`cosign sign-blob --bundle FILE.sigstore.json` per file, `cosign sign` for an image by digest, the signature stored in the registry) and the evidence, all keyless with the workflow's OIDC identity through public Fulcio and the **public** Rekor log. `backends` becomes `cosign`. Evidence is never sent with `cosign attest*` (an attestation's Rekor entry carries the predicate, so the SBOM, scan, review and test evidence would be publicly retrievable): each predicate is written as an in-toto statement file naming the artifact's digest (`FILE.<name>.intoto.json`, or `image.<name>.intoto.json` in `bundle-dir`) and signed with `cosign sign-blob`, so its Rekor entry is a `hashedrekord`. |

`signing-path: github-attestation` forces GitHub's store (a private repository on Enterprise Cloud); `sigstore-keyless-public-rekor` forces the keyless path. The keyless path has no SLSA provenance predicate: the signature's Fulcio certificate records the workflow (`job_workflow_ref`), its commit (Build Signer Digest), the caller's repository, commit and trigger. **The Rekor entries are public and permanent.** On this path each one is a `hashedrekord`: a SHA-256 digest (of an artifact, an image's signed payload or an evidence statement), the signature, and the Fulcio certificate, whose extensions name the repository, the workflow and its ref and commit, the caller's commit, ref and trigger, and the run. No artifact or evidence content goes to the log (the owner accepted exactly this for private repositories on 2026-12-03). The statements and bundles stay private: release assets for files, a workflow artifact (`oci-publish`) for images. The path and each artifact's Rekor log index go to the job summary and the `signing-path` and `rekor-log-indexes` outputs. How a consumer verifies: [verifying](verifying.md#private-repositories-keyless-public-sigstore).

## Usage

```yaml
- id: evidence
  uses: tx0tx/github/.github/actions/evidence@v1
- uses: tx0tx/github/.github/actions/attest@v1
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
| `signing-path` | `auto` | `auto`, `github-attestation` or `sigstore-keyless-public-rekor`; see above. |
| `backends` | `github,cosign` | `github` uses `actions/attest`; `cosign` signs the evidence with public Sigstore keyless signing and stores OCI attestations in the registry. |
| `subject-path` / `subject-name` + `subject-digest` | empty | What to attest: a file or glob, or an image by digest. |
| `image` | empty | `name@sha256:digest` for cosign with a digest subject. A tag is refused. |
| `push-to-registry` | `false` | Push the GitHub attestation to the registry, for images. |
| `provenance` | `true` | SLSA v1 build provenance. |
| `sbom-path`, `vuln-path`, `review-path`, `test-path`, `inputs-path` | empty | Predicate files; an empty one is skipped. Each has a `*-type` input with a default URI. |

Outputs: `provenance-bundle-path` (the Sigstore bundle, for attaching to a release), `provenance-url`, `signing-path`, `rekor-log-indexes` (keyless: one `subject index` line per artifact) and `bundle-dir` (keyless with an image: where `image.sigstore.json` and `image.*.sigstore.json` are, for [verify-attestation](verify-attestation.md)). Keyless file bundles sit beside the file, so a release upload of the directory attaches them.

SLSA provenance is signed by GitHub; for public repositories that goes through the public Sigstore instance. Rekor entries are public: they disclose the workflow identity, repository, ref and commit.

## How it is tested

`tests/attest/guard.test.sh` covers every row of the table above (14 assertions), `signing-path.test.sh` the path choice (18), `cosign.test.sh` and `cosign-sign.test.sh` the cosign calls with a fake `cosign` (12 and 24, including that the keyless path never runs `cosign attest`), and `keyless-path.test.sh` that the action never attests on that path (5). [`test-attest.yaml`](../.github/workflows/test-attest.yaml) signs a throwaway artifact for real on same-repository PRs and `main`, verifies it with all four predicate types, and proves verification **fails** for a tampered artifact and for the wrong signer; its `keyless` job does the same on the `sigstore-keyless-public-rekor` path with cosign, also failing for another signer commit, and checks every Rekor entry it made is a `hashedrekord`.

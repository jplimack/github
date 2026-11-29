# Verifying what this repo publishes

Everything published from here is attested: SLSA v1 build provenance, plus an SBOM, a vulnerability scan, review evidence, test evidence and a record of every input that built it ([predicates](attestation-predicates.md)). It is signed to GitHub's attestation store and the public Sigstore (Rekor) log. An attestation proves nothing until someone verifies it.

## Pin the signer path and SHA, not `@v1`

Provenance names the workflow that built the artifact. Callers use `@v1`, a tag that moves with every release, so `@v1` is **not** an identity a verifier can trust. A verifier pins:

- the **workflow path**, for example `jplimack/github/.github/workflows/oci-publish.yaml`, so only that workflow's signatures count; and
- optionally the **commit SHA** of that workflow (`--signer-digest`), so only an exact, reviewed version counts. The SHA is the `job_workflow_sha` in the signing certificate; `vX.Y.Z` tags are immutable once [immutable releases](adr/ADR-0007-immutable-releases.md) are on.

## Commands

A file (binary, archive, SBOM):

```sh
gh attestation verify app.tar.gz \
  --repo owner/repo \
  --signer-workflow jplimack/github/.github/workflows/go-release.yaml \
  --signer-digest <sha>
```

A container image or Helm chart, by digest:

```sh
gh attestation verify oci://ghcr.io/owner/image@sha256:<digest> \
  --repo owner/repo \
  --signer-workflow jplimack/github/.github/workflows/oci-publish.yaml

cosign verify-attestation ghcr.io/owner/image@sha256:<digest> \
  --type https://in-toto.io/attestation/vulns/v0.1 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github.com/jplimack/github/\.github/workflows/oci-publish\.yaml@'
```

Add `--predicate-type <uri> --format json` to read a specific predicate, for example the review evidence:

```sh
gh attestation verify app.tar.gz --repo owner/repo \
  --signer-workflow jplimack/github/.github/workflows/go-release.yaml \
  --predicate-type https://jplimack.github.io/github/predicates/review-evidence/v1 \
  --format json | jq '.[0].verificationResult.statement.predicate'
```

## Automate it

- In CI, the [verify-attestations](verify-attestations.md) workflow verifies by URL or image digest and applies policy: maximum vulnerability severity, minimum approvals, fully pinned build inputs.
- In a step, use the [verify-attestation](verify-attestation.md) action.

## What each predicate lets you check

| Predicate | Question it answers |
|---|---|
| SLSA provenance | Which workflow, at which commit, on which runner, built this? |
| SBOM | What is in it? |
| Vulnerability scan | What did the scanner find, with which tool and database date? |
| Review evidence | Which PR, who merged it, who approved it, were the required approvals met? With zero required approvals it says so. |
| Test evidence | Which stages ran and passed, coverage, fuzz time, tool versions. |
| Build inputs | Every workflow, action, tool and image that built it, by SHA or digest; were they all pinned? |

Third-party actions cannot be signed by this repo, so they are recorded by digest in the build inputs rather than attested.

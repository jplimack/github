# Verifying what this repo publishes

Everything published from here is attested: SLSA v1 build provenance, plus an SBOM, a vulnerability scan, review evidence, test evidence and a record of every input that built it ([predicates](attestation-predicates.md)). It is signed to GitHub's attestation store and the public Sigstore (Rekor) log. An attestation proves nothing until someone verifies it.

## Pin the signer path and SHA, not `@v1`

Provenance names the workflow that built the artifact. Callers use `@v1`, a tag that moves with every release, so `@v1` is **not** an identity a verifier can trust. A verifier pins:

- the **workflow path**, for example `tx0tx/github/.github/workflows/oci-publish.yaml`, so only that workflow's signatures count; and
- optionally the **commit SHA** of that workflow (`--signer-digest`), so only an exact, reviewed version counts. The SHA is the `job_workflow_sha` in the signing certificate; `vX.Y.Z` tags are immutable once [immutable releases](adr/ADR-0007-immutable-releases.md) are on.

## Commands

A file (binary, archive, SBOM):

```sh
gh attestation verify app.tar.gz \
  --repo owner/repo \
  --signer-workflow tx0tx/github/.github/workflows/go-release.yaml \
  --signer-digest <sha>
```

A container image or Helm chart, by digest:

```sh
gh attestation verify oci://ghcr.io/owner/image@sha256:<digest> \
  --repo owner/repo \
  --signer-workflow tx0tx/github/.github/workflows/oci-publish.yaml

cosign verify-attestation ghcr.io/owner/image@sha256:<digest> \
  --type https://in-toto.io/attestation/vulns/v0.1 \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github.com/tx0tx/github/\.github/workflows/oci-publish\.yaml@'
```

Add `--predicate-type <uri> --format json` to read a specific predicate, for example the review evidence:

```sh
gh attestation verify app.tar.gz --repo owner/repo \
  --signer-workflow tx0tx/github/.github/workflows/go-release.yaml \
  --predicate-type https://jplimack.github.io/github/predicates/review-evidence/v1 \
  --format json | jq '.[0].verificationResult.statement.predicate'
```

## Private repositories: keyless public Sigstore

A private repository on a plan without GitHub attestation storage is signed on the `sigstore-keyless-public-rekor` path ([attest](attest.md#signing-path-github-store-or-keyless-public-sigstore)): there is nothing in GitHub's store, so `gh attestation verify` finds nothing. Verify with cosign instead. The certificate identity is the **reusable workflow** that signed (Fulcio issues the `job_workflow_ref`, for example `https://github.com/tx0tx/github/.github/workflows/go-release.yaml@refs/tags/v2`), not the caller's workflow; pin its path and leave the ref to a regexp, since `@v2` moves.

The public log holds only digests, signatures and certificates. A release archive's signature bundle `FILE.sigstore.json` and its evidence, as signed in-toto statements `FILE.<name>.intoto.json` (`sbom`, `vuln`, `review`, `tests`, `build-inputs`) with bundles `FILE.<name>.intoto.json.sigstore.json`, are release assets of the private repository. For an image they are in the publishing run's `sigstore-<digest>` workflow artifact.

```sh
cosign verify-blob app.tar.gz --bundle app.tar.gz.sigstore.json \
  --certificate-identity-regexp '^https://github\.com/tx0tx/github/\.github/workflows/go-release\.yaml@' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-repository owner/repo

cosign verify-blob app.tar.gz.vuln.intoto.json --bundle app.tar.gz.vuln.intoto.json.sigstore.json \
  --certificate-identity-regexp '^https://github\.com/tx0tx/github/\.github/workflows/go-release\.yaml@' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-repository owner/repo
# then check the statement is about this file
jq -e --arg d "$(sha256sum app.tar.gz | cut -d' ' -f1)" 'any(.subject[]; .digest.sha256 == $d)' app.tar.gz.vuln.intoto.json
```

An image, by digest (the signature and attestations are in the registry; log in first for a private image):

```sh
cosign verify ghcr.io/owner/image@sha256:<digest> \
  --certificate-identity-regexp '^https://github\.com/tx0tx/github/\.github/workflows/oci-publish\.yaml@' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-repository owner/repo
```

cosign has no flag for the signer commit. To pin it, check the certificate's Build Signer Digest (OID `1.3.6.1.4.1.57264.1.10`) equals the `job_workflow_sha` you trust; [`verify-attestation.sh`](../scripts/verify-attestation.sh) `--signing-path sigstore-keyless-public-rekor --signer-digest <sha>` does that from the bundles. The keyless path has no SLSA provenance predicate; the certificate's extensions carry the build identity instead.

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

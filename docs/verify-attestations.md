# verify-attestations

Reusable workflow: a consumer CI gate that verifies an artifact's attestations and applies policy. Fetch an artifact by URL or point at an image by digest; the job fails unless it verifies, and on pull requests posts the result as one sticky comment.

File: [`.github/workflows/verify-attestations.yaml`](../.github/workflows/verify-attestations.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  verify:
    permissions:
      contents: read
      pull-requests: write
    uses: jplimack/github/.github/workflows/verify-attestations.yaml@v1
    with:
      subject: oci://ghcr.io/owner/image@sha256:0123...
      repository: owner/repo
      signer-workflow: jplimack/github/.github/workflows/oci-publish.yaml
      signer-digest: 0123456789abcdef0123456789abcdef01234567
      predicate-types: |
        https://slsa.dev/provenance/v1
        https://in-toto.io/attestation/vulns/v0.1
      fail-on-severity: HIGH
      min-approvals: 1
```

## Inputs

All the inputs of [verify-attestation](verify-attestation.md), plus `runs-on`, and `comment` (default `true`: post the result on pull requests). `subject` is an `https://` URL (downloaded, its sha256 reported) or `oci://name@sha256:digest`; an OCI **tag** is refused, because a tag can move. Output: `result`.

## How it is tested

`tests/verify-attestations/subject.test.sh` covers the subject resolver, including the download branch with a fake `curl` (12 assertions). [`test-verify-attestations.yaml`](../.github/workflows/test-verify-attestations.yaml) runs the real workflow against a GitHub CLI release URL.

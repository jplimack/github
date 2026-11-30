# oci-publish

Reusable workflow: build or push a container image, a Helm chart, or any files as an OCI artifact; scan it; promote version tags by digest; attest it; and verify the attestations it just made. The whole flow runs in one job of this workflow, which is the SLSA Build L3 trust boundary.

File: [`.github/workflows/oci-publish.yaml`](../.github/workflows/oci-publish.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  publish:
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
      pull-requests: read
      checks: read
      statuses: read
    uses: jplimack/github/.github/workflows/oci-publish.yaml@v1
    with:
      image: ghcr.io/owner/app
      version: 1.2.3
      latest: true
```

For a chart set `artifact-type: helm`, `image: ghcr.io/owner/charts` and `chart-path`. For files set `artifact-type: oci-artifact`, `image` and `files` (`path[:media-type]` per line).

## The order, and why

1. **Guard**: refuse to run unless this run may sign ([attest](attest.md)), before anything is built.
2. **Push to a staging tag** `sha-<commit>`. Nothing public yet except an untrusted staging tag.
3. **Scan by digest** ([vuln-scan](vuln-scan.md)). A finding at `fail-on-severity` stops here: no promotion, no signature.
4. **Promote** `1.2.3`, `1.2` and `1` (and `latest`) **by digest** with `oras tag`; a pre-release gets only its full tag ([tags](../scripts/oci-tags.sh)).
5. **SBOM, build inputs, evidence**, then **attest** to GitHub and the public Sigstore log.
6. **Verify** the result pinned to this workflow's path and commit, so a signing mistake fails the publish.

No build caches are used: a restored cache could weaken the build's integrity.

## Inputs and outputs

| Input | Default | Meaning |
|---|---|---|
| `artifact-type` | `image` | `image`, `helm` or `oci-artifact`. |
| `image` | required | Repository without a tag; for helm the OCI base. |
| `version` | empty | Semver to promote to; empty publishes only the staging tag. |
| `latest` | `false` | Also promote `latest` (never for pre-releases). |
| `context`, `dockerfile`, `platforms`, `build-args` | `.`, `Dockerfile`, `linux/amd64,linux/arm64`, empty | Image builds. |
| `chart-path` | empty | Helm chart directory. |
| `files`, `oci-artifact-type` | empty, `application/vnd.unknown.artifact.v1` | oras pushes. |
| `fail-on-severity` | `CRITICAL` | Scan gate; `none` disables it. |
| `backends`, `attest-mode` | `github,cosign`, `production` | See [attest](attest.md). |
| `registry` | `ghcr.io` | Login host. Secrets `registry-username` / `registry-password` default to the actor and `GITHUB_TOKEN`; the vulnerability scan pulls with the same login, so private images work. |

Outputs: `digest`, `reference` (`repository@digest`), `tags`. Verify what it published with [verifying](verifying.md): pin the signer to `jplimack/github/.github/workflows/oci-publish.yaml`.

## How it is tested

`tests/oci-publish/tags.test.sh` (13 assertions) and `push.test.sh` (12, with fake `helm` and `oras`) cover the logic. [`test-oci-publish.yaml`](../.github/workflows/test-oci-publish.yaml) publishes a real image, chart and file artifact to `ghcr.io/<owner>/github-ci-*` on same-repository PRs and `main`, in test mode, and each run verifies its own attestations. Those throwaway packages accumulate tags named `0.0.0-ci.<run id>`; delete old ones from the package settings.

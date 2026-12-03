# vuln-scan

Composite action: scan a workspace path or a digest-pinned image with Trivy, write JSON, SARIF and an in-toto vulnerability predicate, then fail at or above a severity. It does not sign; the `attest` action signs the predicate.

File: [`.github/actions/vuln-scan`](../.github/actions/vuln-scan/action.yml)

## Usage

```yaml
- id: scan
  uses: ./.jp/.github/actions/vuln-scan
  with:
    kind: image
    target: ghcr.io/me/app@sha256:...
    fail-on-severity: HIGH   # default CRITICAL; none reports without failing
```

Every finding is always written to the reports first; the gate runs last, so a failing scan still leaves the evidence. When the gate fails, the action prints every finding at or above the threshold (target, severity, id, package, installed, fixed, title) to the log and the step summary, and uploads `trivy.json` as a workflow artifact (`vuln-scan-<job>-<target hash>`, kept 7 days).

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `target` | input | required | Workspace path (`fs`) or `name@sha256:...` (`image`). Tags are refused. |
| `kind` | input | `fs` | `fs` or `image`. |
| `fail-on-severity` | input | `CRITICAL` | `UNKNOWN`, `LOW`, `MEDIUM`, `HIGH`, `CRITICAL` or `none`. |
| `cache-db` | input | `true` | Cache the vulnerability database with a daily key (`trivy-db-YYYY-MM-DD`). |
| `output-dir` | input | `$RUNNER_TEMP/vuln-scan` | Where `trivy.json`, `trivy.sarif`, `predicate.json` go. |
| `json-path`, `sarif-path`, `predicate-path` | output | | Report files. |
| `counts` | output | | JSON of findings per severity. |
| `db-updated-at` | output | | Database date, also recorded in the predicate. |
| `tool-image`, `tool-version` | output | | Pinned Trivy image and version, for `build-inputs`. |

The predicate follows `https://in-toto.io/attestation/vulns/v0.1` and records scanner image, database date, every finding and the threshold applied.

## Caching and attested jobs

The database cache is a convenience for CI. Do not enable it (`cache-db: 'false'`) in a job that signs an artifact: a poisoned cache could hide findings. Run the scan in its own job before promotion and sign in a later job.

## Permissions

`contents: read`. Image scans of private images read `TRIVY_USERNAME` and `TRIVY_PASSWORD` from the step environment. The Trivy image signature is verified with cosign (installed by `sigstore/cosign-installer`) against the identity in `tools/images.lock` before the container starts. Uploading SARIF to code scanning needs `security-events: write` in the caller.

## The self-checkout is left out

The shared workflows check this repository out at `.jp` in the caller's workspace. Its fixtures are deliberately vulnerable and are not what the caller ships, so the scan of a directory never reads the `.jp` at the root of the target. A `.jp` deeper in the caller's own tree is still included.

## How it is tested

`tests/vuln-scan/test.sh` covers the gate (every threshold, empty reports, invalid names), the predicate shape, and the refusal of tags. `test-vuln-scan.yaml` runs the real Trivy image on a fixture with a known vulnerable dependency (must find and, at HIGH, fail) and on a clean fixture (must pass).

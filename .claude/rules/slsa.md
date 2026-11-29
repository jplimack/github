---
paths:
  - ".github/**"
  - "scripts/**"
  - "docs/**"
---

# SLSA Build L3 and attestations (ADR-0004, ADR-0005)

- **Every published artifact is attested**: container image, Helm chart, other OCI artifact, binary, package, release asset. Attest the artifact by **digest**, never by tag.
- **Predicates, as much evidence as exists**: SLSA v1 build provenance, SBOM, vulnerability scan (tool, version, database date, findings), review evidence (PR, merged-by, reviewers whose state is APPROVED, required checks, ruleset), and for CI runs a test-evidence predicate (tests, coverage, fuzz time, versions).
- **Everything that built the artifact is in its signature.** Each artifact carries a signed `build-inputs` predicate listing every workflow, composite action and third-party action used (transitively), each by resolved commit SHA, plus tool versions (compiler, linters, scanner and its database date) and base image digests. Our own workflows and actions are attested too: every release of this repo has a signed attestation of its source archive and `uses:` manifest, so an artifact's `build-inputs` can be checked back to a signed release. Third-party code cannot be signed by us; it is recorded by digest and `check-policy` rejects any that is not SHA-pinned.
- **Signed publicly**: GitHub's attestation store and the Sigstore (Rekor) log. Rekor entries are public.
- **L3 comes only from a reusable workflow.** Build and attest in a job of the reusable workflow. A composite action runs in the caller's job and is at best L2, so a composite action never signs the final attestation.
- **Sign only on push to the default branch, tags and releases.** Fork PRs and `pull_request_target` never sign. Same-repo PR test runs sign only throwaway test artifacts.
- **Gate before promotion**: push to a staging tag, scan by digest, fail on the severity input, then promote tags by digest.
- Do not restore caches into a release build. Pin every input. Elevate `id-token: write`, `attestations: write` and `packages: write` at job level only; workflow-level stays `contents: read`.
- **Verify before consume** with `verify-attestation`: pin the signer workflow path and `job_workflow_sha`, not the floating `@v1` tag.
- Never claim L3 for something built outside a reusable workflow here; record any exception in an ADR.

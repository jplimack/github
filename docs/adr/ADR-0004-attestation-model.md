---
id: ADR-0004
title: Attest every artifact publicly from a reusable workflow, with build inputs in the signature
status: proposed
date: 2026-11-29
deciders: []
project: github
repos: [github]
governs: [.github/workflows, .github/actions/attest]
supersedes: []
superseded_by: []
builds_on: [ADR-0001]
conflicts_with: []
relates_to: []
decided_in: []
constrains: []
implemented_by: []
enforced_by: []
review_by: ""
waivers: []
---

## Context
The owner requires SLSA Build L3 and as much evidence as possible on everything published, signed to both GitHub's attestation store and the public Sigstore (Rekor) log. GitHub reaches L3 only when the build and attestation run in a reusable workflow; a composite action runs in the caller's job. Fork PRs have no OIDC token.

## Decision
Attest artifacts by digest from jobs inside reusable workflows, on push to the default branch, tags and releases. Predicates: SLSA v1 provenance, SBOM, vulnerability scan, review evidence, test evidence (CI), and `build-inputs` (every workflow, action and tool that built it, by digest). This repo's own releases are attested too. Signing goes to GitHub and Sigstore/Rekor; OCI artifacts also get cosign referrers.

## Alternatives considered
- GitHub-only or Sigstore-only signing — not chosen; the owner asked for both.
- slsa-github-generator — not recorded; assumption: it must be referenced by tag, which conflicts with SHA pinning.

## Consequences
Callers grant `id-token: write`, `attestations: write`, `packages: write`. Rekor entries are public. Third-party actions cannot be signed by us; they are recorded by SHA and must be pinned.

## Premises
- P1. Attestations plus a reusable workflow give SLSA v1 Build L3 — evidence: GitHub documentation.
- P2. Private repositories need Enterprise Cloud for native attestations — evidence: GitHub documentation.
- P3. The public-repo attest path writes a Rekor entry — evidence: assumption (spike S-1).

## Constraints
- C1. No artifact is published without the attestation set — enforced by: unenforced (verify-attestations workflow is a backlog task).
- C2. Signing happens only from reusable workflows — enforced by: unenforced (check-policy extension is a backlog task).

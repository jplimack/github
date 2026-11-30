# tx0tx/github

Reusable GitHub Actions workflows and composite actions, used by the owner's repos (and anyone else) via a floating release train (`@v1`).

## Current phase
Maintenance and growth. Every planned workflow and action is built and tested on real runners: CI, release train, linting, labeling, commit checks, attestation, OCI publishing, Go/Node/Rust CI and release, and Homebrew publishing. New work follows the `add-workflow` skill.

## Outcomes
- A caller can use `@v1`, `@v1.2` or `@v1.2.3` — proven when a test caller workflow resolves each tag after a release.
- No workflow or action merges untested — proven when `make check-tests` fails on a missing `tests/<name>/`.
- Releases are automatic — proven when merging a `feat:`/`fix:` PR yields a release PR, and merging that yields three tags.
- Dependencies stay current — proven when Renovate opens SHA-pin update PRs that pass `ci-gate`.
- Every workflow and action is documented — proven when `docs/<name>.md` exists and README indexes it.
- Every published artifact is attested — proven when `gh attestation verify` and `cosign verify-attestation` pass for its provenance, SBOM, vuln scan, review evidence and build inputs, pinned to the signer workflow SHA.
- Every published artifact is attested — proven when `gh attestation verify` and `cosign verify-attestation` pass for its provenance, SBOM, vuln scan, review evidence and build inputs, pinned to the signer workflow SHA.

## Not this project
- A `semver:*` PR-label release scheme — release-please alone decides versions.
- Org-specific workflows (private registries, internal runners) — they belong in the caller's repo.
- Unsigned or unattested artifacts — every artifact is signed publicly (GitHub and Sigstore/Rekor) from a reusable workflow; there is no opt-out input.
- Unsigned or unattested artifacts — every artifact is signed publicly (GitHub and Sigstore/Rekor) from a reusable workflow; there is no opt-out input.

## Commands
`make help` lists them. `make lint test check` before pushing; `make validate-renovate` checks `renovate.json`.

## Layout
`.github/workflows/` reusable workflows (+ this repo's own CI) · `.github/actions/` composite actions · `tests/<name>/` fixtures and tests · `docs/` one page per workflow/action, `docs/adr/` decisions · `README.md` index · `renovate.json`, `default.json` (the shared Renovate preset for callers), `release-please-config.json`.

## Constraints
- Reusable workflows take a `runs-on` input, default `ubuntu-latest`; this repo's own CI uses `ubicloud-standard-2`.
- PRs are small and grouped (`small-prs.md`); logic and pins exist once (`dry.md`); artifacts are attested (`slsa.md`).
- PRs are small and grouped (`small-prs.md`); logic and pins exist once (`dry.md`); artifacts are attested (`slsa.md`).
- New dependencies, new third-party actions, and renaming or removing any workflow, action, input, output or secret need the owner's approval.

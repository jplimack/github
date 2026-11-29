# jplimack/github

Reusable GitHub Actions workflows and composite actions, used by the owner's repos (and anyone else) via a floating release train (`@v1`).

## Current phase
Building. The first slice (repo CI, release train, `go-ci` workflow, `resolve-go-version` action) is live: v1.0.0 is released and `@v1`, `@v1.0`, `@v1.0.0` resolve.

## Outcomes
- A caller can use `@v1`, `@v1.2` or `@v1.2.3` — proven when a test caller workflow resolves each tag after a release.
- No workflow or action merges untested — proven when `make check-tests` fails on a missing `tests/<name>/`.
- Releases are automatic — proven when merging a `feat:`/`fix:` PR yields a release PR, and merging that yields three tags.
- Dependencies stay current — proven when Renovate opens SHA-pin update PRs that pass `ci-gate`.
- Every workflow and action is documented — proven when `docs/<name>.md` exists and README indexes it.

## Not this project
- A `semver:*` PR-label release scheme — release-please alone decides versions.
- Org-specific workflows (private registries, internal runners) — they belong in the caller's repo.

## Commands
`make help` lists them. `make lint test check` before pushing; `make validate-renovate` checks `renovate.json`.

## Layout
`.github/workflows/` reusable workflows (+ this repo's own CI) · `.github/actions/` composite actions · `tests/<name>/` fixtures and tests · `docs/` one page per workflow/action, `docs/adr/` decisions · `README.md` index · `renovate.json`, `release-please-config.json`.

## Constraints
- Reusable workflows take a `runs-on` input, default `ubuntu-latest`; this repo's own CI uses `ubicloud-standard-2`.
- New dependencies, new third-party actions, and renaming or removing any workflow, action, input, output or secret need the owner's approval.

# Grooming journal

Append-only. One entry per pass: what was found, what was decided, what changed, and the counts.

## 2026-11-29 — built the outline without grooming

The owner asked to build everything. Tasks T-0001 to T-0016 were implemented directly, so none went through grooming (`charlotte-backlog` refuses draft → done) and all stay `draft`. D-004 and D-006 were answered with their recommendations; D-001, D-002, D-003 and D-005 need the owner.

Verified locally (2026-11-29): `actionlint` clean; `shellcheck` zero warnings; `make test` 50 assertions across 4 suites pass; `make check` passes; `renovate-config-validator --strict` passes; the Go fixture passes `go vet`, `go test -race`, `govulncheck` v1.10.0 and `golangci-lint` v2.15.0.

Not verified (needs GitHub): every job in `ci.yaml`, `ci-gate`, `release.yaml` (App token, release-please, floating tags), the `go-ci` matrix on `ubicloud-standard-2`, and Renovate itself.

Decisions taken while building, to confirm in grooming:
- T-0009 no longer `reuses` T-0011: a reusable workflow cannot safely call a sibling action (`./` resolves against the caller; `@v1` mixes versions). Documented in docs/resolve-go-version.md.
- T-0010 tests the passing fixture on two runner labels only; a failing fixture cannot be an expected failure of a reusable-workflow job.
- T-0014 and T-0015 were each built whole; grooming still flags them as too wide.
- Release secrets are the variable `APP_CLIENT_ID` and secret `APP_PRIVATE_KEY` (the action takes a client id), not `APP_ID` as ADR-0001 says.

## 2026-11-29 — first run on GitHub

PR #1 passed all 13 checks on the first run, including `go-ci` on `ubuntu-latest` and `ubicloud-standard-2` and `ci-gate`. After merge, release-please opened release PR #2 (1.0.0, via a `Release-As` footer); CI ran on it, which confirms the App token triggers workflows. Merging it created `v1.0.0`, and the floating-tags job moved `v1` and `v1.0` to the same commit (checked with `git rev-parse`). The `main` ruleset is active. D-001 to D-006 are all answered.

Still not evidenced: Renovate opening its first PR, and a minor or patch release moving `v1` and `v1.x` forward (covered by the local tag tests only). The GitHub App is installed on all repositories, not only this one.

## 2026-11-29 — removed resolve-go-version

The owner judged `resolve-go-version` pointless: `actions/setup-go` with `go-version-file` does the same, and nothing here called it. T-0011 and T-0012 are cancelled in practice (both stay draft files). Removing an action is a breaking change under ADR-0001, so this ships as `feat!:`.

## 2026-11-29 — everything planned is built

Merged since the first wrap-up: pr-size, wait-for-checks, helm-lint, rust-ci and rust-setup, attest, evidence, verify-attestation and verify-attestations, oci-publish (image, helm, oci-artifact), go-release, node-release, rust-release and release-artifacts, homebrew-release. v2.1.0 is the first immutable release; v2, v2.1 and v2.1.0 resolve to one commit.

Verified on real GitHub runners: signing and verification of a throwaway artifact, including failure for a tampered file and the wrong signer; an image, a chart and a file artifact published and attested; Go, Node and Rust release archives signed and verified; verification of a real third-party release; a Homebrew formula generated from verified archives.

Not exercised, because they need credentials: publishing to npm or crates.io, pushing to a real Homebrew tap, installing a private-source formula. ADR-0004 to ADR-0007 are still `proposed`; only the owner accepts them. Bugs found building this, all fixed with tests: matrix context in a job output name, tab-IFS `read` collapsing empty fields, an `EXIT` trap on a function-local variable (twice), a shared array carrying docker flags into tool arguments, command substitution swallowing a failed digest check, and a relative output path broken by `cd`.

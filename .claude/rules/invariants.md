# Invariants

These hold everywhere in jplimack/github. A change that breaks one is wrong even if every test passes; say so
and stop rather than work around it.

- **Three tags per release.** Each release pushes `vX.Y.Z`, `vX.Y` and `vX`; `vX.Y.Z` is never moved or deleted; `vX`/`vX.Y` only advance within their line.
- **Breaking means major.** Removing/renaming a workflow, action, input, output or secret, or changing a default, ships as `feat!:`/`BREAKING CHANGE`.
- **No untested workflow.** Every file in `.github/workflows/` (reusable) and `.github/actions/*` has `tests/<name>/`; `make check-tests` enforces it.
- **No hardcoded runner in reusable workflows.** `runs-on` comes from an input defaulting to `ubuntu-latest`.
- **Third-party `uses:` are SHA-pinned** with a `# vX.Y.Z` comment; local/own-release refs use tags.
- **Least privilege.** Every workflow declares top-level `permissions:` (default `contents: read`); no secrets in the repo.
- **Conventional PR titles.** Squash-merge titles are conventional commits, since release-please reads them.

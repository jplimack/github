# Dependency updates

[Renovate](https://docs.renovatebot.com) keeps this repository's pins current, using the hosted Mend Renovate GitHub App and [`renovate.json`](../renovate.json).

- Third-party actions are pinned by commit SHA with a `# vX.Y.Z` comment (`helpers:pinGitHubActionDigests`). Renovate bumps both together.
- The default versions of `golangci-lint` and `govulncheck` in `go-ci.yaml` are bumped through a regex manager that reads the `# renovate:` comments beside them.
- Tool images in [`tools/images.lock`](../tools/images.lock) are bumped (digest and tag together) through a second regex manager that reads the `# renovate:` marker on each line. See [run-tool](run-tool.md).
- Update PRs use `chore(deps):` titles and the `dependencies` label, and must pass `ci-gate` like any other PR.

`make validate-renovate` checks the config; CI runs it.

Callers of this repository do not need Renovate to track `@v1`; they only need it if they pin an exact tag.

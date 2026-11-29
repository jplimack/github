# Small, grouped pull requests

- One logical group per PR, about 500 changed lines at most (lockfiles and generated files excluded). If a change is larger, split it in dependency order and write the sequence down first.
- Each PR is green and shippable on its own. Tests, docs and the README entry go in the PR with the code they cover.
- Additive before breaking: add the new input or workflow in one PR, migrate callers in the next, remove the old in a major.
- Every commit is a valid conventional commit, because rebase merges give release-please each commit, not the PR title.
- Dependency updates arrive grouped (Renovate `groupName`), not one PR per package.

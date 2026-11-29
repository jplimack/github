# Release process

Callers pin a floating tag and never bump hashes:

| Reference | Moves with |
|---|---|
| `@v1` | every `1.x.y` release |
| `@v1.2` | every `1.2.y` release |
| `@v1.2.3` | never |

Every release pushes all three tags.

## How a release happens

1. Merge PRs whose commits are conventional commits (`feat:`, `fix:`, `feat!:` ...). This repo allows rebase merges, so release-please reads every commit, not the PR title; [conventional-commits](conventional-commits.md) fails a PR whose commits or title are invalid.
2. [release-please](https://github.com/googleapis/release-please) opens or updates a release PR with the changelog and next version.
3. Merging the release PR creates `vX.Y.Z` and a GitHub release.
4. In the same run, [`scripts/floating-tags.sh`](../scripts/floating-tags.sh) force-moves `vX` and `vX.Y` to the new tag, refusing to move either backwards, and [`scripts/verify-tags.sh`](../scripts/verify-tags.sh) fails the run unless all three tags point at one commit.

| Change | Version bump |
|---|---|
| `fix:` | patch |
| `feat:` | minor |
| `feat!:` or a `BREAKING CHANGE:` footer | major |

Removing or renaming a workflow, action, input, output or secret, or changing a default, is breaking.

## One-time setup

1. Create a GitHub App with `Contents` and `Pull requests` write access and install it on this repository. A token from the default `GITHUB_TOKEN` would not trigger CI on the release PR.
2. Add the repository variable `APP_CLIENT_ID` and the secret `APP_PRIVATE_KEY`.
3. In the `main` ruleset require only the `ci-gate` check (see [repo CI](repo-ci.md)), and let the App bypass any tag-protection rule so it can move `vX` and `vX.Y`.

## First release

The manifest starts at `0.0.0`, so the first `feat:` would produce `0.1.0`. To start the train at `v1.0.0`, put a `Release-As: 1.0.0` footer in the commit message of the first change merged. This path is untested until the first release runs.

## Why a GitHub App

Events created by `GITHUB_TOKEN` do not start other workflow runs. A token minted from the App does, so release PRs run the required gate. See [ADR-0001](adr/ADR-0001-release-train-release-please-three-tags.md).

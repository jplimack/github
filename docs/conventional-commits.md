# conventional-commits

Reusable workflow: check that a pull request's commits (and title) work with release-please, predict the release they cause, and post one sticky comment with the fix.

File: [`.github/workflows/conventional-commits.yaml`](../.github/workflows/conventional-commits.yaml)

## Why both commits and title

release-please reads commit messages on the default branch. A rebase merge keeps every commit, so every message matters and the PR title is ignored. A squash merge creates one commit titled with the PR title, so only the title matters. `merge-method` says which of the two your repository uses.

## Usage

```yaml
name: PR
on: [pull_request]
permissions:
  contents: read
jobs:
  commits:
    permissions:
      contents: read
      pull-requests: write # for the sticky comment
    uses: jplimack/github/.github/workflows/conventional-commits.yaml@v1
    with:
      merge-method: rebase # rebase | squash | both (default)
```

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `runs-on` | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `merge-method` | `both` | `rebase` checks commits, `squash` checks the title, `both` checks both. |
| `comment` | `true` | Post the sticky comment (key `conventional-commits`, via [pr-comment](pr-comment.md)). The report always goes to the job summary too. |
| `config-file` | `release-please-config.json` | Source of hidden changelog sections and the pre-major bump flags. Defaults apply if absent. |
| `manifest-file` | `.release-please-manifest.json` | Current version. The newest `vX.Y.Z` tag is the fallback. |

No secrets, no outputs. Runs only on `pull_request`; it is skipped on other events. A fork PR gets a read-only token, so the comment falls back to the job summary.

## What is checked

Per message: the subject is `type(scope)!: description` with a lowercase known type (the defaults plus any type in your `changelog-sections`), a non-empty scope if parentheses are present, a space after the colon and a non-empty description. `BREAKING CHANGE:` / `BREAKING-CHANGE:` footers must be uppercase (release-please ignores other spellings). A `Release-As:` footer must be a semantic version such as `2.0.0` (release-please errors on `v2.0.0`). `fixup!`, `squash!` and `amend!` commits are rejected. Merge commits are skipped.

## Predicted release

Mirrors release-please v17: a release happens only if some change has a visible changelog type or is breaking; hidden types (`chore`, `ci`, `test` here) alone give "no release". The bump is major for `!` or a breaking footer, minor for `feat`, otherwise patch, adjusted by `bump-minor-pre-major` and `bump-patch-for-minor-pre-major`. A `Release-As` footer forces the version. With several packages in the config only the level is shown, not a version.

The predictor is a tested bash reimplementation, not release-please itself: running release-please's parser would mean installing its npm tree on every PR. Rules were checked against release-please 17.11.2's parser and versioning strategy.

## How it is tested

`tests/conventional-commits/test.sh` runs a message matrix (every rule above, valid and invalid) and drives `check` against a throwaway git repository: bump levels, hidden types, `Release-As`, merge commits, pre-major flags, tag fallback and exit codes. [`test-conventional-commits.yaml`](../.github/workflows/test-conventional-commits.yaml) runs the real workflow for every merge method on `ubuntu-latest` and `ubicloud-standard-2`, and `ci.yaml` calls it on this repository's own pull requests (replacing the old PR-title check).

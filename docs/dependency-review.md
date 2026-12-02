# dependency-review

Reusable workflow: on a pull request, compare the dependencies it adds or changes against GitHub's advisory database with [`actions/dependency-review-action`](https://github.com/actions/dependency-review-action) and fail on a vulnerable new version.

File: [`.github/workflows/dependency-review.yaml`](../.github/workflows/dependency-review.yaml)

## Usage

```yaml
name: Dependency review
on: pull_request
permissions: {}
jobs:
  review:
    permissions:
      contents: read
      pull-requests: write
    uses: tx0tx/github/.github/workflows/dependency-review.yaml@v2
    with:
      fail-on-severity: high
```

## Inputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label ([runners](runners.md)). |
| `fail-on-severity` | input | `high` | Lowest severity that fails the check: `low`, `moderate`, `high` or `critical`. |

Permissions the caller's job must grant: `contents: read`, `pull-requests: write` (the summary is posted as a comment when the check fails).

## Requirements

- Trigger it on `pull_request`; the action needs the base and head commits of a pull request.
- It reads the **dependency graph**. That is on for public repositories. A **private** repository needs the dependency graph enabled and GitHub Advanced Security (Code Security), otherwise the job fails with "Dependency review is not supported on this repository".
- A pull request from a fork has a read-only token, so the comment cannot be posted. This repository's CI skips the job for forks.

## How it is tested

[`tests/dependency-review/test.sh`](../tests/dependency-review/test.sh) checks the inputs, permissions and the digest pin statically. [`test-dependency-review.yaml`](../.github/workflows/test-dependency-review.yaml) runs the real workflow, and [`ci.yaml`](../.github/workflows/ci.yaml) calls it on every same-repository pull request, so it doubles as this repository's own review.

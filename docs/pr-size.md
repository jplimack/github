# pr-size

Reusable workflow: post one advisory comment when a pull request changes more lines than a target. It never blocks merging.

File: [`.github/workflows/pr-size.yaml`](../.github/workflows/pr-size.yaml)

## Usage

```yaml
on: pull_request
permissions:
  contents: read
jobs:
  size:
    permissions:
      contents: read
      pull-requests: write
    uses: jplimack/github/.github/workflows/pr-size.yaml@v1
    with:
      threshold: 500
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `threshold` | input | `500` | Changed lines above which the comment is posted. |
| `exclude-globs` | input | empty | Extra globs to leave out of the count, one per line. |
| `lines` | output | | Changed lines counted. |
| `over` | output | | `true` when over the threshold. |

Lockfiles and generated files are excluded by default. The comment is a sticky [pr-comment](pr-comment.md) keyed `pr-size`; it is posted only when over, so a PR that later shrinks keeps a stale comment.

## Efficiency

The count comes from `git diff --numstat` after a treeless fetch (`scripts/fetch-pr.sh`, shared with the [labeler](pr-labeler.md)), so there are no REST file listings and no PR code is checked out. Within the target it makes no API call at all.

## How it is tested

`tests/pr-size/test.sh` covers the threshold boundary and the comment text. On a pull request [`test-pr-size.yaml`](../.github/workflows/test-pr-size.yaml) runs the real workflow with a threshold of 0 and asserts `over=true`.

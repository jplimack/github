# pr-labeler

Reusable workflow: label a pull request for size, complexity, focus area and optionally conventional type and breaking changes. It uses `git`, not the REST file listing, and spends one API read and at most one write per run (see the [efficiency rule](../.claude/rules/efficiency.md)).

File: [`.github/workflows/pr-labeler.yaml`](../.github/workflows/pr-labeler.yaml)

## Usage

```yaml
on:
  pull_request_target:
    types: [opened, synchronize, reopened]

permissions:
  contents: read

jobs:
  label:
    permissions:
      contents: read
      issues: write
      pull-requests: write
    uses: jplimack/github/.github/workflows/pr-labeler.yaml@v1
    with:
      type-labels: true
```

`pull_request_target` gives fork PRs a token that can write labels. The workflow is safe there: it never checks out or runs pull request code, it only fetches the PR head (`refs/pull/<n>/head`) and diffs it. On plain `pull_request`, fork PRs have a read-only token, so pass `dry-run: true` for them.

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label. |
| `areas-file` | input | empty | Path in the caller's base branch of a `label<TAB>glob` map. Empty uses this repo's [`config/pr-areas.tsv`](../config/pr-areas.tsv). |
| `size-xs`, `size-s`, `size-m`, `size-l` | input | 50, 250, 1000, 2500 | Upper bounds (exclusive) of XS, S, M, L. |
| `exclude-globs` | input | empty | Extra newline separated globs excluded from size. |
| `type-labels` | input | `false` | Add `type/<feat, fix, ...>` from commit subjects. |
| `breaking-label` | input | `false` | Add `breaking` when a commit has `!:` or `BREAKING CHANGE`. |
| `dry-run` | input | `false` | Print the changes, write nothing. |
| `labels` | output | | Comma separated desired labels. |
| `api-calls` | output | | API calls made. |

## Labels

**Size** counts added plus deleted lines from `git diff --numstat`, excluding lockfiles and generated files (`*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `go.sum`, `*.pb.go`, `*_generated.go`, `*.min.js`, ... see [`scripts/diff-stats.sh`](../scripts/diff-stats.sh)). Under 1000 lines is medium, 2500 and above is XL:

| Label | Changed lines |
|---|---|
| `size/XS` | < 50 |
| `size/S` | < 250 |
| `size/M` | < 1000 |
| `size/L` | < 2500 |
| `size/XL` | >= 2500 |

**Area** is `area/<label>` for every file matching a glob in the map (`*` also matches `/`; a line is `label`, a tab, `glob`).

**Complexity** is a deterministic score, the sum of:

| Signal | Points |
|---|---|
| files changed: 5-19 / 20-49 / 50+ | 1 / 2 / 3 |
| directories (first two path levels): 3-5 / 6-10 / 11+ | 1 / 2 / 3 |
| a workflow or action file changed | +2, and +1 more if a `permissions` line changed |
| a dependency manifest or lockfile changed | +1 |
| a commit marked breaking | +2 |
| 100+ code lines with no test lines / tests under 20% of code | +2 / +1 |

`complexity/low` is 0-1, `medium` 2-4, `high` 5 or more.

## Safe label handling

Only labels starting with `size/`, `complexity/`, `area/` (and `type/` when enabled) are managed: stale ones are removed, no other label is ever removed. `breaking` is only added. Missing labels are created once with a color. Per run: one GraphQL read (PR labels plus the repo's labels containing `/`), no write when nothing changed, otherwise one `PUT` of the resulting label set. The `api-budget` summary shows the cost.

## How it is tested

Unit tests: [`tests/scripts/diff-stats.test.sh`](../tests/scripts/diff-stats.test.sh), [`pr-labels.test.sh`](../tests/scripts/pr-labels.test.sh) (every size boundary, exclusions, areas, complexity cases, label diffing) and [`apply-labels.test.sh`](../tests/scripts/apply-labels.test.sh) (call counts with a stubbed `gh`). [`tests/pr-labeler/test.sh`](../tests/pr-labeler/test.sh) runs the whole script against a local remote that mimics `refs/pull/<n>/head`. [`test-pr-labeler.yaml`](../.github/workflows/test-pr-labeler.yaml) labels this repository's own PRs (dry run for forks).

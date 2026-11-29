# pr-comment

Composite action: create or update one sticky comment on a pull request. Every workflow in this repo that talks to a PR author goes through it, so there is one implementation (see [DRY](../.claude/rules/dry.md)).

File: [`.github/actions/pr-comment`](../.github/actions/pr-comment/action.yml)

## Usage

```yaml
permissions:
  contents: read
  pull-requests: write # job level is enough
steps:
  - uses: jplimack/github/.github/actions/pr-comment@v1
    with:
      key: commit-check
      body: |
        ### Commit check
        All commits are valid conventional commits.
```

Calling it again with the same `key` on the same PR replaces the comment instead of adding a new one.

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `key` | input | required | Lowercase letters, digits and hyphens. One comment per key per PR. |
| `body` | input | required | Markdown body. |
| `issue-number` | input | the triggering PR | PR to comment on. |
| `token` | input | `github.token` | Token that can write PR comments. |
| `comment-id` | output | | Id of the comment, empty when the fallback was used. |

## How it works

The action renders a hidden `<!-- jp:<key> -->` marker above the body, finds an existing comment containing that marker with [`peter-evans/find-comment`](https://github.com/peter-evans/find-comment), and writes it with [`peter-evans/create-or-update-comment`](https://github.com/peter-evans/create-or-update-comment) in replace mode. Keys are validated so a key cannot close the marker.

## Forks

A fork PR's token is read-only, so writing fails. The action does not fail the job: it writes the same body to the job summary and prints a warning.

## How it is tested

`tests/pr-comment/test.sh` covers the body rendering and key validation. On a same-repo PR, [`ci.yaml`](../.github/workflows/ci.yaml) calls the real action twice and fails unless both calls return the same comment id, which proves the comment is updated in place.

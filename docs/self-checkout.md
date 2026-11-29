# self-checkout

Composite action: check out the repository that holds the running reusable workflow, at the exact commit it runs from, into `.jp`. A reusable workflow then uses its sibling actions and scripts at the same version as itself.

File: [`.github/actions/self-checkout`](../.github/actions/self-checkout/action.yml)

## Why

In a reusable workflow, `uses: ./.github/actions/x` resolves against the **caller's** repository, and referencing a sibling by `@v1` mixes versions. `job.workflow_repository` and `job.workflow_sha` name the workflow's own repository and commit. The action checks that out and fails if `HEAD` is not that commit. Decision and evidence: [ADR-0005](adr/ADR-0005-actions-vs-workflows-and-self-checkout.md).

## Usage

```yaml
steps:
  - uses: jplimack/github/.github/actions/self-checkout@v1
  - uses: ./.jp/.github/actions/sbom
    with:
      target: dist
  - run: .jp/scripts/image-ref.sh trivy
```

Attested build jobs avoid executing any action by a floating tag. They use the same four lines inline instead (the only value that matters is the pinned `actions/checkout`):

```yaml
- uses: actions/checkout@<sha> # vX.Y.Z
  with:
    repository: ${{ job.workflow_repository }}
    ref: ${{ job.workflow_sha }}
    path: .jp
    persist-credentials: false
```

`actionlint` (1.7.x) does not know the `job.workflow_*` properties yet. In a workflow file write `${{ fromJSON(toJSON(job)).workflow_sha }}`; inside a composite action the plain form lints fine.

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `path` | input | `.jp` | Directory to check out into. |
| `token` | input | `github.token` | Token used to fetch the repository. |
| `path` | output | | Directory used. |
| `repository` | output | | `owner/name` of the workflow's repository. |
| `sha` | output | | Commit checked out. |

## Permissions

`contents: read`. The default token reads public repositories; a private shared repo needs a token that can read it.

## How it is tested

`test-self-checkout.yaml` runs the real action and compares `.jp` `HEAD` with `github.sha`, and checks that the inline `fromJSON(toJSON(job))` form gives the same commit. The cross-repository case (caller in another repository) was proven by spike S-1, see ADR-0005.

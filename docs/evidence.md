# evidence

Composite action: collect the review-evidence predicate (and optionally a test-evidence predicate) for a commit, ready for the [attest](attest.md) action.

File: [`.github/actions/evidence`](../.github/actions/evidence/action.yml)

## Usage

```yaml
permissions:
  contents: read
  pull-requests: read
  checks: read
  statuses: read
steps:
  - id: evidence
    uses: jplimack/github/.github/actions/evidence@v1
    with:
      stages: |
        lint=success
        test=success
      coverage: '87.5'
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `repository`, `sha` | input | the running repo and commit | What to collect evidence for. |
| `review` | input | `true` | Collect the review-evidence predicate. |
| `stages` | input | empty | `name=result` lines for test evidence; empty skips it. |
| `coverage`, `fuzz-time`, `tools` | input | empty | Extra test-evidence data. |
| `review-path`, `review-type`, `test-path`, `test-type` | output | | Files and their predicate type URIs. |

## What review evidence says

The pull request the commit came from, who merged it, who approved it (the **latest** review of each person counts, so a later "changes requested" cancels an earlier approval), the approvals the branch rules require, whether they were met, and the check results. It is honest about gaps: a commit with no pull request says so, and a branch that requires no approvals says so, rather than inventing approvers. It costs two API calls (one GraphQL, one REST for the branch rules). Schemas: [attestation predicates](attestation-predicates.md).

## How it is tested

`tests/evidence` has 40 assertions with a fake `gh`: latest-review-wins, required-approval arithmetic, no-PR commits, missing rules, call counts. [`test-evidence.yaml`](../.github/workflows/test-evidence.yaml) runs the real action and validates both predicates.

# scorecard

Reusable workflow: run [OpenSSF Scorecard](https://scorecard.dev) on the calling repository, upload the SARIF to code scanning, and publish the score so the badge and the [viewer](https://scorecard.dev/viewer/) work.

File: [`.github/workflows/scorecard.yaml`](../.github/workflows/scorecard.yaml)

## Usage

```yaml
name: Scorecard
on:
  push:
    branches: [main]
  schedule:
    - cron: '15 14 * * 0'
  branch_protection_rule:
permissions: {}
jobs:
  scorecard:
    uses: tx0tx/github/.github/workflows/scorecard.yaml@v2
    permissions:
      contents: read
      security-events: write
      id-token: write
      actions: read
```

Badge, once a run has published:

```markdown
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/OWNER/REPO/badge)](https://scorecard.dev/viewer/?uri=github.com/OWNER/REPO)
```

## Inputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Accepted for consistency with the other workflows and **ignored**: see below. |
| `publish-results` | input | `true` | Publish to the Scorecard API. Only push, schedule and `branch_protection_rule` runs on the default branch can publish; pass `false` elsewhere. |

Permissions the caller's job must grant: `contents: read`, `security-events: write`, `id-token: write`, `actions: read`. The workflow itself holds only `contents: read` at the top level and elevates in its single job.

## Runner

Do not pass a Ubicloud label. The Scorecard API rejects results unless the job runs on a GitHub-hosted Ubuntu runner, and it reads the label from the workflow file as text, so the job hardcodes `ubuntu-latest` instead of `${{ inputs.runs-on }}`. This is the one workflow `make check-policy` lets hardcode a runner (`LITERAL_RUNNER_WORKFLOWS` in [`scripts/check-policy.sh`](../scripts/check-policy.sh)).

## What the API verifies

With `publish-results: true` the API fetches the workflow file that ran and rejects it unless:

- there is no top-level `env` or `defaults`, and no workflow-level `write` permission;
- only the Scorecard job holds `id-token: write`; it has no `env`, `defaults`, `container` or `services`;
- its `runs-on` is a single literal label matching `ubuntu-latest` or `ubuntu-NN.NN` (22.04 or newer, optional `-arm`);
- every step is a `uses:` step (no `run:`) of `actions/checkout`, `actions/upload-artifact`, `github/codeql-action/upload-sarif`, `ossf/scorecard-action` or `step-security/harden-runner` (also `actions/create-github-app-token`), and a SHA pin must belong to that action's repository (imposter-commit check).

[`tests/scorecard/test.sh`](../tests/scorecard/test.sh) asserts these rules against the workflow file, so a change that would make publishing fail breaks `make test`.

## Reusable workflows are accepted

The verifier reads the workflow named by the signing certificate's `job_workflow_ref`, which is this file at the caller's ref (`tx0tx/github/.github/workflows/scorecard.yaml@refs/tags/v2`), not the caller's file. Evidence, from the `ossf/scorecard-webapp` source before the API moved to `ossf/scorecard-infra` (commit `c2d48da`, 2026-09-08):

- `app/server/post_results.go`, `getAndVerifyWorkflowContent`: "Organization and repo of the (possibly) reusable workflow"; when the workflow repository differs from the analyzed repository it downloads the file at the certificate's workflow ref (which may be a tag such as `refs/tags/v2`) instead of the analyzed commit.
- PR #295, "Support POST workflow verification for inter-repo reusable workflows", with end-to-end tests `reusable-workflow-inter-repo-results.json` and `reusable-workflow-intra-repo-results.json`.
- `app/server/verify_workflow.go` (latest change f2e9814, 2026-08-07) holds the rules above.

Caveat: the server code now lives in `ossf/scorecard-infra`, which was not read. Acceptance is proven only up to that migration; the first run of the dogfood workflow in this repository confirms it today (check the published score at `https://api.scorecard.dev/projects/github.com/tx0tx/github`).

The default branch check uses the analyzed repository, so each caller must run on its own default branch.

## How it is tested

[`test-scorecard.yaml`](../.github/workflows/test-scorecard.yaml) runs the real workflow with `publish-results: false`, because publishing from a `pull_request` event is not supported. The publish path is checked statically by `tests/scorecard/test.sh` and end to end by the dogfood run on `main`.

# wait-for-checks

Reusable workflow: wait until every other check on a commit has completed successfully, minus an exclusion list. Use it to gate a release or deploy on checks that live in other workflows.

File: [`.github/workflows/wait-for-checks.yaml`](../.github/workflows/wait-for-checks.yaml)

## Usage

```yaml
jobs:
  wait:
    permissions:
      contents: read
      checks: read
      statuses: read
      actions: read
    uses: tx0tx/github/.github/workflows/wait-for-checks.yaml@v1
    with:
      exclude: |
        deploy*
        nightly / *
  release:
    needs: wait
    # ...
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `runs-on` | input | `ubuntu-latest` | Runner label. |
| `sha` | input | PR head, else the run's commit | Commit to wait on. |
| `include` | input | empty | Wait only for checks matching these globs, one per line. Empty waits for every check. `exclude` is applied after it. |
| `exclude` | input | empty | Check-name globs to ignore, one per line. |
| `expect` | input | empty | Globs that must appear first, for workflows not yet queued. |
| `include-own-run` | input | `false` | Also wait on the calling run's other jobs. |
| `min-checks` | input | `1` | Fewest checks that must exist. |
| `settle-seconds` | input | `20` | Seconds of unbroken success before passing. |
| `timeout-seconds` | input | `1800` | Give up after this long. |
| `mode` | input | `poll` | `evaluate` looks once and fails unless already green. |
| `result`, `failed`, `waited-seconds`, `api-calls` | output | | Outcome, failed check names, time and API use. |

## Semantics

- **Success, neutral and skipped** count as passing. **Failure, cancelled, timed out, action required, stale** fail the wait immediately (it does not wait for the rest).
- A **re-run** supersedes the earlier run of the same check name.
- The caller's **own run is ignored** by default, so the job cannot wait for itself. With `include-own-run: true` you must exclude this job and anything that depends on it.
- The **settle window** and `expect` stop a workflow that has not been queued yet from being missed.
- Commit statuses (not only check runs) are included.

## Rate limits

One GraphQL call per poll (a second only when there are more than 100 checks), with the interval backing off from 10 to 60 seconds. The job summary shows the API calls used through [api-budget](api-budget.md). In `evaluate` mode it makes a single call, for callers triggered by `workflow_run`.

## How it is tested

`tests/wait-for-checks/test.sh` covers the decision rules (30 assertions: reruns, exclusions, self-exclusion, expectations, statuses). `tests/wait-for-checks/poll.test.sh` runs the real loop against a fake `gh` (pending then success, fail fast, timeout, pagination, evaluate mode). [`test-wait-for-checks.yaml`](../.github/workflows/test-wait-for-checks.yaml) waits, with `include`, for one fixture sibling job of its own run that sleeps 20 seconds, so it holds a runner for about a minute instead of waiting for the whole CI run.

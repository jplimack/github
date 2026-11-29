# api-budget

Composite action: print the GitHub API rate limit before and after a job, together with the call count the job's own scripts reported, into the job summary. It backs the [efficiency rule](../.claude/rules/efficiency.md): every workflow that calls the API shows what it cost.

File: [`.github/actions/api-budget`](../.github/actions/api-budget/action.yml)

## Usage

```yaml
steps:
  - uses: jplimack/github/.github/actions/api-budget@v1
    with:
      phase: start
  - id: work
    run: ./my-script.sh # writes api-calls=<n> to $GITHUB_OUTPUT
  - uses: jplimack/github/.github/actions/api-budget@v1
    if: always()
    with:
      phase: end
      calls: ${{ steps.work.outputs.api-calls }}
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `phase` | input | required | `start` records the budget, `end` prints the report. |
| `calls` | input | `unreported` | Calls the scripts counted themselves (their `api-calls` output). |
| `label` | input | the job id | Heading of the report. |
| `token` | input | `github.token` | Token used to read the rate limit. |
| `remaining` | output | | Core requests left after `end`. |
| `used` | output | | Core requests used between `start` and `end`. |

## Notes

- The `rate_limit` endpoint is free: reading it does not spend budget.
- `used` is the whole token's consumption between the two snapshots, so concurrent jobs on the same token inflate it. The script-reported `calls` is the exact figure for one script.
- The state travels between phases through the `JP_API_BUDGET_START` environment variable, so both phases must run in the same job.
- Requires `gh` and `jq`, which GitHub-hosted and Ubicloud runners provide.

## The `api-calls` convention

Any script that calls the API counts its calls and writes `api-calls=<n>` to `$GITHUB_OUTPUT` (or prints it). Workflows hand that to `calls`.

## How it is tested

`tests/api-budget/test.sh` runs `budget.sh` against a stubbed `gh` (start, end, missing start, a reset budget). [`test-api-budget.yaml`](../.github/workflows/test-api-budget.yaml) runs the real action around one real API call.

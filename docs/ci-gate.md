# ci-gate

Composite action: the single required check of a workflow. It passes when every job in `needs` succeeded or was skipped, and fails on a failed or cancelled job.

File: [`.github/actions/ci-gate`](../.github/actions/ci-gate/action.yml)

## Usage

```yaml
jobs:
  ci-gate:
    if: always()
    needs: [lint, test, build]          # every job, including the change-detection job
    runs-on: ubuntu-latest
    steps:
      - uses: tx0tx/github/.github/actions/ci-gate@v2
        with:
          needs: ${{ toJSON(needs) }}
          detector: changes             # optional, see below
```

Make the job's name `ci-gate` and require that one check in the ruleset: skipped jobs (nothing in their area changed) count as passing, and a job that is not listed in `needs` is invisible to the gate.

## Inputs

| Name | Default | Meaning |
|---|---|---|
| `needs` | required | `${{ toJSON(needs) }}` of the calling job. |
| `detector` | empty | Name of a change-detection job. It must also have succeeded, so a broken detector cannot make every job look skipped. |

## Why an action and not a reusable workflow

A job that calls a reusable workflow is reported as `<caller job> / <called job>` (this repository's own checks show it, for example `actionlint / actionlint`). A required check named `ci-gate` would never match `ci-gate / gate`. An action runs inside the caller's job, so the check keeps the name the ruleset knows.

## How it is tested

`tests/ci-gate/test.sh` covers [`scripts/ci-gate.sh`](../scripts/ci-gate.sh) (success, skipped, failed, cancelled, detector, malformed input). [`test-ci-gate.yaml`](../.github/workflows/test-ci-gate.yaml) runs the real action on canned `needs` documents and checks it fails where it should. This repository's own `ci-gate` job uses it.

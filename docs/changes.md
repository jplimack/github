# changes

Composite action: say which areas of [`ci/areas.tsv`](../ci/areas.tsv) a pull request or push touches, so a job can run only when its files changed. Every CI workflow of this repository starts with it.

File: [`.github/actions/changes`](../.github/actions/changes/action.yml)

## Usage

```yaml
jobs:
  changes:
    runs-on: ubuntu-latest
    outputs:
      areas: ${{ steps.detect.outputs.areas }}
    steps:
      - uses: actions/checkout@<sha>
        with:
          fetch-depth: 0
          persist-credentials: false
      - id: detect
        uses: tx0tx/github/.github/actions/changes@v2   # reads ci/areas.tsv of the checked-out repository
  test-go:
    needs: changes
    if: fromJSON(needs.changes.outputs.areas).go
    uses: ./.github/workflows/test-go.yaml
```

The checkout must be full (`fetch-depth: 0`): the action diffs the base and head commits of a pull request. A push, a new branch and a change to the `shared` area turn every area on. The output is `areas`, a JSON object of area name to boolean. The rules and the map format are in [repo CI](repo-ci.md); the logic is [`scripts/changes.sh`](../scripts/changes.sh) and [`scripts/ci-changes.sh`](../scripts/ci-changes.sh).

## How it is tested

`tests/changes/changes.test.sh` and `ci-changes.test.sh` cover the matching rules and the event handling. [`test-changes.yaml`](../.github/workflows/test-changes.yaml) runs the real action and checks the output has an entry for every area.

# Testing

Nothing merges untested. Every reusable workflow and composite action needs:

1. A directory `tests/<name>/` where `<name>` is the workflow file name without `.yaml`, or the action directory name.
2. An internal `.github/workflows/test-<name>.yaml` (`workflow_call`) that exercises it, called from a job in [`ci.yaml`](../.github/workflows/ci.yaml).
3. That job listed in the `needs:` of `ci-gate`, and an area in `ci/areas.tsv` so it only runs when its files change (see [repo CI](repo-ci.md)).

`make check-tests` enforces the first two and the area outputs.

## Adding a test for a workflow

Put a fixture in `tests/<name>/`, write `test-<name>.yaml` that calls the workflow against it, call that from `ci.yaml` behind its area, and add the job to `ci-gate`. [`tests/go-ci/fixture`](../tests/go-ci/fixture) is the example. Run it on more than one `runs-on` label when the runner matters.

## Adding a test for an action

Keep the logic in a script beside `action.yml` so it can be tested without GitHub, test the script in `tests/<name>/test.sh`, and call the real action from `ci.yaml` to prove the wiring. [`pr-comment`](pr-comment.md) is the example.

## Shell tests

Plain bash, no framework. Source [`tests/lib.sh`](../tests/lib.sh) and use `assert_eq`, `assert_status` and `assert_contains`, then call `finish`. Files named `*test.sh` under `tests/` run with `make test`. Scripts pass shellcheck with no warnings.

## Seeded violations

[`tests/scripts/checks.test.sh`](../tests/scripts/checks.test.sh) builds a throwaway repository and breaks one rule at a time to prove each check fails on the violation, not only passes on clean input.

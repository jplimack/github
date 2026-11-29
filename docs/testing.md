# Testing

Nothing merges untested. Every reusable workflow and composite action needs:

1. A directory `tests/<name>/` where `<name>` is the workflow file name without `.yaml`, or the action directory name.
2. A job in [`ci.yaml`](../.github/workflows/ci.yaml) that runs it: `uses: ./.github/workflows/<name>.yaml` or `uses: ./.github/actions/<name>`.
3. That job listed in the `needs:` of `ci-gate`.

`make check-tests` enforces the first two.

## Adding a test for a workflow

Put a fixture in `tests/<name>/`, add a job to `ci.yaml` that calls the workflow against it, and add the job to `ci-gate`. [`tests/go-ci/fixture`](../tests/go-ci/fixture) is the example. Run it on more than one `runs-on` label when the runner matters.

## Adding a test for an action

Keep the logic in a script beside `action.yml` so it can be tested without GitHub, test the script in `tests/<name>/test.sh`, and call the real action from `ci.yaml` to prove the wiring. [`resolve-go-version`](resolve-go-version.md) is the example.

## Shell tests

Plain bash, no framework. Source [`tests/lib.sh`](../tests/lib.sh) and use `assert_eq`, `assert_status` and `assert_contains`, then call `finish`. Files named `*test.sh` under `tests/` run with `make test`. Scripts pass shellcheck with no warnings.

## Seeded violations

[`tests/scripts/checks.test.sh`](../tests/scripts/checks.test.sh) builds a throwaway repository and breaks one rule at a time to prove each check fails on the violation, not only passes on clean input.

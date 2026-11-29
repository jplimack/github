# Repository CI

[`ci.yaml`](../.github/workflows/ci.yaml) runs on every pull request and every push to `main`, on `ubicloud-standard-2`.

| Job | Runs |
|---|---|
| Lint | `make lint-install lint`: actionlint on workflows, shellcheck on scripts |
| Repo checks | `make check`: tests, policy and docs checks |
| Script tests | `make test` |
| PR title | `scripts/check-pr-title.sh` on pull requests |
| Renovate config | `make validate-renovate` |
| Test resolve-go-version action | runs the action on a fixture and asserts the output |
| Test go-ci | calls `go-ci` on a fixture, on `ubuntu-latest` and `ubicloud-standard-2` |
| `ci-gate` | fails unless every job above succeeded (a skipped job fails it) |

## The gate

`ci-gate` is the only required status check. Add each new test job to its `needs:` list; `ci-gate` then covers it with no ruleset change. Skipped jobs count as failures, so a job that must be conditional skips its steps, not itself.

## Required ruleset

On `main`: require a pull request, require the `ci-gate` status check, block force pushes. Applying it is a manual step in the repository settings.

## Checks that enforce the invariants

| Command | Fails when |
|---|---|
| `make check-tests` | a reusable workflow or action has no `tests/<name>/`, or `ci.yaml` never runs it |
| `make check-policy` | a workflow has no top-level `permissions:`, a third-party `uses:` is not SHA-pinned with a `# vX` comment, or a reusable workflow hardcodes `runs-on` |
| `make check-docs` | a reusable workflow or action has no `docs/<name>.md` or README entry |

See [testing](testing.md) for how to add a test.

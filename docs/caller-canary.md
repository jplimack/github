# Caller canary

A breaking change to an input of a reusable workflow must fail here, before the floating `@v2` tag moves it under a real repository.

[`tests/callers/`](../tests/callers) holds one file per real caller (retry, slacker, styles, charlotte, biscotrader, template-go): a copy of every job that calls a `tx0tx/github` reusable workflow, with its `with:`, `secrets:` and `permissions:` as the repository has them, pointed at this checkout's workflow (`uses: ./.github/workflows/<name>.yaml`). `make check-callers` (part of `make check`, so part of CI) lints them with actionlint, which fails on:

- an input the caller passes that the workflow no longer defines (a removal or a rename),
- a required input the caller does not pass,
- a type mismatch (for example a boolean given to a string input) and an unknown secret.

Only the caller's own context is excused (`needs`, `inputs` and matrix values of jobs that are not copied), through [`tests/callers/.actionlint.yaml`](../tests/callers/.actionlint.yaml). actionlint also reads the strings `"true"`/`"false"` as booleans, so the one string input callers pass them to (`floating-tags` of release-please) is excused by name.

## Refreshing the copies

```sh
scripts/sync-callers.sh          # all six, or name the repositories
```

It reads each repository's `.github/workflows` with `gh`, keeps the jobs that call this repository's workflows, drops `needs`, `if`, `environment` and `concurrency`, and prefixes each job with its file name. Run it when a caller changes its `with:` blocks, and commit the result. The copies are static: they prove the interface still fits, not that a caller's own scripts still pass.

## How it is tested

`tests/scripts/callers.test.sh` builds a throwaway repository and breaks one thing at a time (removed input, missing required input, wrong type, excused caller context, no copies) and runs the sync against a fake `gh`.

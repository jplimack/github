# Runners

Every reusable workflow except [`scorecard`](scorecard.md) takes a `runs-on` string input that defaults to `ubuntu-latest`. A caller picks its own runner:

```yaml
with:
  runs-on: ubicloud-standard-2
```

## Why a default of `ubuntu-latest`

A runner label only works for accounts that have it. `ubicloud-standard-2` needs the Ubicloud app installed on the calling account, so a caller without it would hang waiting for a runner. `ubuntu-latest` works everywhere, and public repositories get it free.

## This repository's own CI

The repository's own workflows ([`ci.yaml`](../.github/workflows/ci.yaml), [`release.yaml`](../.github/workflows/release.yaml)) run on `ubicloud-standard-2`. The `go-ci` test runs on both labels so neither default regresses. [`actionlint`](../.github/actionlint.yaml) is told about the `ubicloud-standard-2` label.

## Rules

- A reusable workflow never hardcodes a runner; `make check-policy` fails if it does. The one exception is [`scorecard`](scorecard.md), which takes no `runs-on` input and whose job must run on a literal GitHub-hosted `ubuntu-latest` label for the Scorecard API to accept published results.
- Only a single label string is supported, not a label set.

#!/usr/bin/env bash
# Stand-in for build-inputs-fetch.sh: a tiny offline "GitHub" for the fixture workflow.
set -euo pipefail
case "$1 ${2:-} ${3:-} ${4:-}" in
  "resolve acme/loose v1 ") echo 3333333333333333333333333333333333333333 ;;
  "file acme/composite 2222222222222222222222222222222222222222 sub/action.yml")
    printf 'runs:\n  using: composite\n  steps:\n    - uses: actions/cache@4444444444444444444444444444444444444444 # v6.1.0\n' ;;
  "file acme/loose 3333333333333333333333333333333333333333 action.yml") printf 'runs:\n  using: node24\n' ;;
  "file actions/cache 4444444444444444444444444444444444444444 action.yml") printf 'runs:\n  using: node24\n' ;;
  "file actions/checkout 1111111111111111111111111111111111111111 action.yml") printf 'runs:\n  using: node24\n' ;;
  *) echo "fake-fetch: unexpected call: $*" >&2; exit 1 ;;
esac

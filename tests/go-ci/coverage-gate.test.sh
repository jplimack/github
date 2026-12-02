#!/usr/bin/env bash
# The per-package coverage gate against a hand-written profile.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
readonly GATE="${HERE}/../../scripts/go-coverage-gate.sh"
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

cat >"${WORK}/profile" <<'PROFILE'
mode: atomic
example.com/m/pkg/retry/a.go:1.1,2.2 3 1
example.com/m/pkg/retry/a.go:3.1,4.2 1 0
example.com/m/pkg/retry/sub/b.go:1.1,2.2 2 1
example.com/m/pkg/backoff/c.go:1.1,2.2 2 2
example.com/m/pkg/backoff/c.go:3.1,4.2 2 0
example.com/m/internal/store/d.go:1.1,2.2 5 5
example.com/m/main.go:1.1,2.2 2 1
PROFILE
gate() { "${GATE}" "${WORK}/profile" example.com/m "$1"; }

assert_status 'a package at its minimum passes' 0 gate 'pkg/retry=75'
assert_contains 'the report names the package' "${OUT}" 'coverage pkg/retry: 75.0% (minimum 75%)'
assert_status 'a package below its minimum fails' 1 gate 'pkg/retry=76'
assert_contains 'the failure names package and numbers' "${OUT}" 'coverage pkg/retry: 75.0% is below 76%'
assert_status 'a subpackage is not part of its parent' 0 gate 'pkg/retry/sub=100'
assert_status 'the root package is the dot' 0 gate '\.=50'
assert_status 'an alternation applies to every package it names' 1 gate 'pkg/(retry|backoff)=60'
assert_contains 'and names the one that fails' "${OUT}" 'coverage pkg/backoff: 50.0% is below 60%'
assert_contains 'a package that passes is still reported' "${OUT}" 'coverage pkg/retry: 75.0% (minimum 60%)'
assert_status 'every rule is applied' 1 gate $'internal/store=100\npkg/backoff=100'
assert_status 'the regexp is anchored: a prefix matches nothing' 1 gate 'pkg=1'
assert_contains 'a rule that matches nothing is named' "${OUT}" "rule 'pkg' matches no package"
assert_status 'a rule without a percent fails' 1 gate 'pkg/retry'
assert_status 'a non-numeric percent fails' 1 gate 'pkg/retry=high'
assert_status 'a blank rule list passes' 0 gate ''
assert_status 'a missing profile fails' 1 "${GATE}" "${WORK}/none" example.com/m 'a=1'
assert_status 'wrong arguments are a usage error' 1 "${GATE}"
finish

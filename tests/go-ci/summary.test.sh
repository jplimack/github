#!/usr/bin/env bash
# shellcheck disable=SC2016 # the markdown under test contains literal backticks, not command substitutions
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SUMMARY="${HERE}/../../scripts/go-test-summary.sh"
readonly GOOD="${HERE}/json/good.json"
readonly FAILING="${HERE}/json/failing.json"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

summary() { "${SUMMARY}" summary "$@"; }

echo "a passing run"
assert_status "the summary renders" 0 summary "${GOOD}"
assert_contains "it says passed" "${OUT}" "## Go tests: ✅ passed"
assert_contains "it counts the passing tests" "${OUT}" "**3** passed · **0** failed"
assert_contains "it shows package coverage" "${OUT}" '| `example.com/fixture` | ✅ pass |'
assert_contains "coverage is a percentage" "${OUT}" "50.0%"
assert_eq "a passing run has no failure section" no "$([[ ${OUT} == *"### Failed tests"* ]] && echo yes || echo no)"

echo "a failing run"
assert_status "the failing summary renders" 0 summary "${FAILING}"
assert_contains "it says failed" "${OUT}" "## Go tests: ❌ failed"
assert_contains "it has a failed tests section" "${OUT}" "### Failed tests"
assert_contains "the failure message is shown" "${OUT}" "add_test.go:8: Add(2, 3) = -1, want 5"
assert_contains "failures are collapsible blocks" "${OUT}" "<details open><summary><code>TestAdd</code>"
assert_eq "run and pause noise is dropped" no "$([[ ${OUT} == *"=== RUN"* ]] && echo yes || echo no)"
assert_contains "a failing subtest is listed" "${OUT}" "FuzzAdd/seed#0"
assert_eq "its failing parent is folded into it, not listed separately" 0 "$(grep -c '<code>FuzzAdd</code>' <<<"${OUT}" || true)"

echo "annotations"
# The module directory is repo-relative in real use, so run from the repository root.
cd "${HERE}/../.."
assert_status "annotations for the failing run" 0 "${SUMMARY}" annotations "${FAILING}" tests/go-ci/fixture-failing
assert_contains "an error command at the file and line" "${OUT}" "::error file=tests/go-ci/fixture-failing/add_test.go,line=8"
assert_contains "the title names the test, colon escaped" "${OUT}" "title=Test failure%3A TestAdd"
assert_contains "the message follows" "${OUT}" "::Add(2, 3) = -1, want 5"
assert_eq "two failing locations, two annotations" 2 "$(grep -c '^::error' <<<"${OUT}")"
assert_status "no annotations for a passing run" 0 "${SUMMARY}" annotations "${GOOD}" tests/go-ci/fixture
assert_eq "nothing is printed" "" "${OUT}"

echo "edge cases"
cat >"${TMP}/mixed.json" <<'JSON'
this line is build noise, not JSON
{"Action":"run","Package":"example.com/m/sub","Test":"TestSlow"}
{"Action":"output","Package":"example.com/m/sub","Test":"TestSlow","Output":"    sub_test.go:7: 100% wrong, a,b: bad\n"}
{"Action":"fail","Package":"example.com/m/sub","Test":"TestSlow","Elapsed":2.5}
{"Action":"pass","Package":"example.com/m/sub","Test":"TestFast","Elapsed":0.001}
{"Action":"skip","Package":"example.com/m/sub","Test":"TestSkipped","Elapsed":0}
{"Action":"fail","Package":"example.com/m/sub","Elapsed":2.6}
{"Action":"output","Package":"example.com/m/broken","Output":"# example.com/m/broken\n"}
{"Action":"output","Package":"example.com/m/broken","Output":"broken.go:3:1: syntax error\n"}
{"Action":"fail","Package":"example.com/m/broken","Elapsed":0}
JSON
assert_status "noise lines are ignored" 0 summary "${TMP}/mixed.json"
assert_contains "counts include a skip" "${OUT}" "**1** passed · **1** failed · **1** skipped"
assert_contains "the slow test is ranked" "${OUT}" '### Slowest tests'
assert_contains "slowest shows its time" "${OUT}" '| `TestSlow` | `example.com/m/sub` | 2.5s |'
assert_eq "a fast test is not listed as slow" no "$([[ ${OUT} == *"| \`TestFast\`"* ]] && echo yes || echo no)"
assert_contains "a package that failed to build is called out" "${OUT}" "### Packages that failed to build or run"
assert_contains "its compiler output is shown" "${OUT}" "broken.go:3:1: syntax error"

mkdir -p "${TMP}/svc/api"
printf 'module example.com/m\n\ngo 1.27\n' >"${TMP}/svc/api/go.mod"
assert_status "a module in a subdirectory gets repo-relative paths" 0 "${SUMMARY}" annotations "${TMP}/mixed.json" "${TMP}/svc/api"
assert_contains "the package subdirectory is part of the path" "${OUT}" "file=${TMP}/svc/api/sub/sub_test.go,line=7"
assert_contains "commas and colons in a message survive, percent is escaped" "${OUT}" "::100%25 wrong, a,b: bad"

assert_status "a missing file is a usage error" 2 summary "${TMP}/none.json"
assert_status "annotations need a module directory" 2 "${SUMMARY}" annotations "${GOOD}" "${TMP}/none"
assert_status "a directory without go.mod is an error" 1 "${SUMMARY}" annotations "${GOOD}" "${TMP}"
assert_status "an unknown subcommand is a usage error" 2 "${SUMMARY}" nope
finish

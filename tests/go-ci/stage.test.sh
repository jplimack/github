#!/usr/bin/env bash
# Runs every go-ci stage against the passing and the failing fixture: a failing stage must fail.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
readonly STAGE="${HERE}/../../scripts/go-ci-stage.sh"
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"

# stage <fixture> <stage>  runs the stage inside the fixture with the inputs from the environment.
stage() {
  (cd "${HERE}/$1" && "${STAGE}" "$2")
}

GOOD=fixture
BAD=fixture-failing
export GO_CI_FUZZ_TIME=2s
export GO_CI_INTEGRATION_TAGS=integration
export GO_CI_E2E=./e2e.sh
export GO_CI_GOVULNCHECK_VERSION=v1.10.0

assert_status 'test passes on the good fixture' 0 stage "${GOOD}" test
assert_status 'test fails on the failing fixture' 1 stage "${BAD}" test
assert_status 'test without race and coverage passes' 0 env GO_CI_RACE=false GO_CI_COVERAGE=false bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'coverage-min above actual fails' 1 env GO_CI_COVERAGE_MIN=101 bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_contains 'coverage-min failure says why' "${OUT}" 'below coverage-min'
assert_status 'coverage-min below actual passes' 0 env GO_CI_COVERAGE_MIN=1 bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'test-flags are passed through' 0 env GO_CI_TEST_FLAGS='-run TestAdd -count=1' GO_CI_TEST_TIMEOUT=2m bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"

assert_status 'fuzz passes on the good fixture' 0 stage "${GOOD}" fuzz
assert_contains 'fuzz names the target' "${OUT}" 'fuzzed 1 target(s)'
assert_status 'fuzz fails on the failing fixture' 1 stage "${BAD}" fuzz

assert_status 'integration by tags passes' 0 stage "${GOOD}" integration
assert_status 'integration by tags fails on the failing fixture' 1 stage "${BAD}" integration
assert_status 'integration command passes' 0 env GO_CI_INTEGRATION=true bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' integration"
assert_status 'integration with nothing configured fails' 1 env GO_CI_INTEGRATION_TAGS= bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' integration"

assert_status 'e2e passes on the good fixture' 0 stage "${GOOD}" e2e
assert_status 'e2e fails on the failing fixture' 1 stage "${BAD}" e2e
assert_status 'e2e env reaches the command' 0 env GO_CI_STAGE_ENV=E2E_EXPECT=4 GO_CI_E2E_SETUP=true bash -c "cd '${HERE}/${BAD}' && GO_CI_E2E='[[ \${E2E_EXPECT} == 4 ]]' '${STAGE}' e2e"
assert_status 'a malformed env line fails' 1 env GO_CI_STAGE_ENV=NOEQUALS bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' e2e"

assert_status 'unknown stage is rejected' 1 "${STAGE}" nonsense

echo "pretty test output"
SUMMARY_FILE=$(mktemp)
trap 'rm -f "${SUMMARY_FILE}"' EXIT
rm -rf "${HERE}/${GOOD}/.go-ci-reports" "${HERE}/${BAD}/.go-ci-reports"
assert_status 'test writes the JSON and JUnit reports' 0 stage "${GOOD}" test
assert_eq 'test.json exists' yes "$([[ -s ${HERE}/${GOOD}/.go-ci-reports/test.json ]] && echo yes || echo no)"
assert_eq 'junit.xml exists' yes "$([[ -s ${HERE}/${GOOD}/.go-ci-reports/junit.xml ]] && echo yes || echo no)"
assert_status 'the default format groups output for the Actions log' 1 stage "${BAD}" test
# On a CI runner gotestsum adds ANSI colors, so compare the text with them stripped.
# shellcheck disable=SC2001 # a regex over ANSI escape sequences cannot be written as ${var//pattern/}
plain_out() { sed $'s/\x1b\\[[0-9;]*m//g' <<<"${OUT}"; }
assert_contains 'failures are grouped' "$(plain_out)" '::group::FAIL TestAdd'
assert_contains 'failures become inline annotations' "${OUT}" '::error file='
assert_contains 'the annotation names the failing test' "${OUT}" 'title=Test failure%3A TestAdd'
GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" GO_CI_MODULE_DIR=tests/go-ci/fixture-failing assert_status 'a failing run still fails the stage' 1 stage "${BAD}" test
assert_contains 'the job summary says failed' "$(cat "${SUMMARY_FILE}")" '## Go tests: ❌ failed'
assert_contains 'the summary shows the failing line' "$(cat "${SUMMARY_FILE}")" 'add_test.go:8'
assert_contains 'annotations use repo-relative paths' "${OUT}" 'file=tests/go-ci/fixture-failing/add_test.go'
: >"${SUMMARY_FILE}"
GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" assert_status 'a passing run summarises as passed' 0 stage "${GOOD}" test
assert_contains 'the summary says passed' "$(cat "${SUMMARY_FILE}")" '✅ passed'
GO_CI_TEST_SUMMARY=false GO_CI_TEST_ANNOTATIONS=false GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" assert_status 'summary and annotations can be turned off' 1 stage "${BAD}" test
assert_eq 'no annotation when annotations are off' no "$([[ ${OUT} == *'::error file='* ]] && echo yes || echo no)"
GO_CI_TEST_FORMAT=testdox assert_status 'testdox format passes' 0 stage "${GOOD}" test
assert_contains 'testdox prints readable names' "$(plain_out)" '✓ Add'
GO_CI_TEST_FORMAT=plain assert_status 'plain keeps the old go test output' 0 stage "${GOOD}" test
assert_eq 'plain writes no JSON report' no "$([[ ${OUT} == *'::group::'* ]] && echo yes || echo no)"
GO_CI_TEST_FORMAT=sparkles assert_status 'an unknown format is rejected' 1 stage "${GOOD}" test
assert_contains 'the error lists the valid formats' "${OUT}" 'github-actions'
rm -rf "${HERE}/${GOOD}/.go-ci-reports" "${HERE}/${BAD}/.go-ci-reports"
finish

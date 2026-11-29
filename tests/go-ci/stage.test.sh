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

finish

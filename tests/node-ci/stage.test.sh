#!/usr/bin/env bash
# Runs the node-ci stages against the failing fixture and a bare project: a failing stage must fail.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
readonly STAGE="${HERE}/../../scripts/node-ci-stage.sh"
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"

BARE=$(mktemp -d)
trap 'rm -rf "${BARE}"' EXIT
readonly BARE
echo '{"name":"bare","version":"0.0.0"}' >"${BARE}/package.json"

# in_dir <dir> <env...> -- <stage>  runs a stage in a directory with npm as the package manager.
stage() {
  local dir=$1 stage_name=$2
  shift 2
  (cd "${dir}" && env NODE_CI_PM=npm "$@" "${STAGE}" "${stage_name}")
}

BAD="${HERE}/fixture-failing"

for name in lint typecheck test build; do
  assert_status "${name} fails on the failing fixture" 1 stage "${BAD}" "${name}"
done
assert_status 'custom lint command overrides the script' 0 stage "${BAD}" lint NODE_CI_LINT_COMMAND=true
assert_status 'custom test command overrides the script' 0 stage "${BAD}" test NODE_CI_TEST_COMMAND=true
assert_status 'a failing custom command fails' 1 stage "${BAD}" build NODE_CI_BUILD_COMMAND=false

assert_status 'lint without a script is skipped' 0 stage "${BARE}" lint
assert_contains 'the skip is announced' "${OUT}" 'stage skipped'
assert_status 'build without a script is skipped' 0 stage "${BARE}" build
assert_status 'test without a script fails' 1 stage "${BARE}" test
assert_contains 'the missing test says why' "${OUT}" 'no test command'

assert_status 'integration command passes' 0 stage "${BARE}" integration NODE_CI_INTEGRATION=true
assert_status 'integration command fails' 1 stage "${BARE}" integration NODE_CI_INTEGRATION=false
assert_status 'integration without a command fails' 1 stage "${BARE}" integration
assert_status 'e2e env and setup reach the command' 0 stage "${BARE}" e2e NODE_CI_STAGE_ENV=WANT=1 NODE_CI_E2E_SETUP=true "NODE_CI_E2E=[[ \${WANT} == 1 ]]"
assert_status 'e2e fails when the command fails' 1 stage "${BAD}" e2e NODE_CI_E2E=false
assert_status 'unknown stage is rejected' 1 "${STAGE}" nonsense

finish

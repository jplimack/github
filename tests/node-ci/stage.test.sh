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


echo "make"
plan() { env NODE_CI_MAKE_TARGETS="$1" "${STAGE}" make-plan; }
assert_status 'make-plan splits on spaces, commas and newlines' 0 plan $'check gallery,lint\ntest'
assert_eq 'the plan is a JSON array' '["check","gallery","lint","test"]' "${OUT}"
assert_status 'make-plan refuses a target that looks like an option' 1 plan 'check --always-make'
assert_contains 'and names it' "${OUT}" "'--always-make' is not a plain target name"
assert_status 'make-plan refuses shell syntax in a name' 1 plan 'check;rm'
assert_status 'make-plan needs a target' 1 plan '   '
MAKEDIR=$(mktemp -d)
printf '.PHONY: ok bad\nok:\n\ttouch ran-ok\nbad:\n\t@exit 7\n' >"${MAKEDIR}/Makefile"
assert_status 'make runs the target in the project directory' 0 stage "${MAKEDIR}" make NODE_CI_MAKE_TARGET=ok
assert_eq 'and it ran' yes "$([[ -f ${MAKEDIR}/ran-ok ]] && echo yes || echo no)"
assert_status 'a failing target fails the stage' 2 stage "${MAKEDIR}" make NODE_CI_MAKE_TARGET=bad
assert_status 'make without a target is refused' 1 stage "${MAKEDIR}" make
assert_status 'make refuses an option as a target' 1 stage "${MAKEDIR}" make NODE_CI_MAKE_TARGET=--version
rm -rf "${MAKEDIR}"

finish

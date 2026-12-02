#!/usr/bin/env bash
# Run one node-ci stage (lint, typecheck, test, integration, e2e, vuln, build, make) from the project directory,
# or print the make matrix (make-plan).
# Configuration arrives through NODE_CI_* environment variables set by .github/workflows/node-ci.yaml.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
# shellcheck source=ci-lib.sh
source "${HERE}/ci-lib.sh"

readonly DEFAULT_AUDIT_LEVEL=high

usage() {
  echo 'usage: node-ci-stage.sh lint|typecheck|test|integration|e2e|vuln|build|make|make-plan' >&2
}

has_script() {
  [[ -f package.json ]] && jq -e --arg name "$1" '.scripts[$name]' package.json >/dev/null
}

# run_script <name> runs a package.json script with the detected package manager.
run_script() {
  "${NODE_CI_PM:?}" run "$1"
}

# pm_exec <bin> [args...] runs a locally installed binary.
pm_exec() {
  case ${NODE_CI_PM:?} in
    npm) npx --no-install "$@" ;;
    pnpm) pnpm exec "$@" ;;
    yarn) yarn run "$@" ;;
  esac
}

# run_custom_or_script <command> <script> runs the command if set, else the package.json script.
run_custom_or_script() {
  if [[ -n $1 ]]; then
    bash -c "$1"
  else
    run_script "$2"
  fi
}

# optional_stage <stage> <command> <script> runs the stage, or skips it when it has nothing to run.
optional_stage() {
  if [[ -z $2 ]] && ! has_script "$3"; then
    echo "::notice::no ${1} command or package.json script; stage skipped"
    return 0
  fi
  run_custom_or_script "$2" "$3"
}

stage_lint() {
  optional_stage lint "${NODE_CI_LINT_COMMAND:-}" lint
}

stage_typecheck() {
  if [[ -z ${NODE_CI_TYPECHECK_COMMAND:-} ]] && ! has_script typecheck && [[ -f tsconfig.json ]]; then
    pm_exec tsc --noEmit
    return 0
  fi
  optional_stage typecheck "${NODE_CI_TYPECHECK_COMMAND:-}" typecheck
}

stage_test() {
  if [[ -z ${NODE_CI_TEST_COMMAND:-} && ${NODE_CI_COVERAGE:-true} == true ]] && has_script test:coverage; then
    run_script test:coverage
    return 0
  fi
  if [[ -z ${NODE_CI_TEST_COMMAND:-} ]] && ! has_script test; then
    die 'no test command or package.json test script'
  fi
  run_custom_or_script "${NODE_CI_TEST_COMMAND:-}" test
}

stage_integration() {
  [[ -n ${NODE_CI_INTEGRATION:-} ]] || die 'integration command is empty'
  export_env "${NODE_CI_STAGE_ENV:-}"
  bash -c "${NODE_CI_INTEGRATION}"
}

stage_e2e() {
  [[ -n ${NODE_CI_E2E:-} ]] || die 'e2e command is empty'
  export_env "${NODE_CI_STAGE_ENV:-}"
  if [[ -n ${NODE_CI_PLAYWRIGHT:-} ]]; then
    local -a browsers
    mapfile -t browsers < <(split "${NODE_CI_PLAYWRIGHT}")
    pm_exec playwright install --with-deps "${browsers[@]}"
  fi
  [[ -z ${NODE_CI_E2E_SETUP:-} ]] || bash -c "${NODE_CI_E2E_SETUP}"
  bash -c "${NODE_CI_E2E}"
}

stage_vuln() {
  local level=${NODE_CI_AUDIT_LEVEL:-${DEFAULT_AUDIT_LEVEL}}
  case ${NODE_CI_PM:?} in
    npm) npm audit --audit-level="${level}" ;;
    pnpm) pnpm audit --audit-level "${level}" ;;
    yarn)
      if [[ $(yarn --version) == 1.* ]]; then yarn audit --level "${level}"; else yarn npm audit --severity "${level}"; fi
      ;;
  esac
}

stage_build() {
  optional_stage build "${NODE_CI_BUILD_COMMAND:-}" build
}

# stage_make_plan prints the make targets of NODE_CI_MAKE_TARGETS as a JSON array, one matrix leg each.
# Targets are separated by whitespace or commas; a name that make could read as an option is refused.
stage_make_plan() {
  local list=${NODE_CI_MAKE_TARGETS:-} target
  local -a targets=()
  list=${list//,/ }
  list=${list//$'\n'/ }
  while IFS= read -r target; do
    [[ -n ${target} ]] || continue
    [[ ${target} =~ ^[A-Za-z0-9_][A-Za-z0-9_./+%-]*$ ]] || die "make target '${target}' is not a plain target name"
    targets+=("${target}")
  done < <(split "${list}")
  [[ ${#targets[@]} -gt 0 ]] || die 'make-targets has no target'
  printf '%s\n' "${targets[@]}" | jq -Rsc 'split("\n") | map(select(. != ""))'
}

# stage_make runs one Makefile target on the toolchain node-setup prepared.
stage_make() {
  local target=${NODE_CI_MAKE_TARGET:?NODE_CI_MAKE_TARGET is required}
  [[ ${target} =~ ^[A-Za-z0-9_][A-Za-z0-9_./+%-]*$ ]] || die "make target '${target}' is not a plain target name"
  make -- "${target}"
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  case $1 in
    lint | typecheck | test | integration | e2e | vuln | build | make) "stage_$1" ;;
    make-plan) stage_make_plan ;;
    *)
      usage
      return 1
      ;;
  esac
}

main "$@"

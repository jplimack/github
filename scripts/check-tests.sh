#!/usr/bin/env bash
# Every reusable workflow and composite action needs tests/<name>/, a test-<name>.yaml workflow,
# and a job in ci.yaml that calls it. Every area in ci/areas.tsv needs a `changes` output in ci.yaml.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
readonly CI="${ROOT}/.github/workflows/ci.yaml"
readonly AREAS="${ROOT}/ci/areas.tsv"
readonly SHARED_AREA=shared
STATUS=0

fail() {
  echo "error: $1" >&2
  STATUS=1
}

# check_tested <kind> <name> verifies the three pieces of testing for one workflow or action.
check_tested() {
  local kind=$1 name=$2
  [[ -d "${ROOT}/tests/${name}" ]] || fail "${kind} '${name}' has no tests/${name}/"
  [[ -f "${ROOT}/.github/workflows/test-${name}.yaml" ]] || fail "${kind} '${name}' has no .github/workflows/test-${name}.yaml"
  grep -Fq "./.github/workflows/test-${name}.yaml" "${CI}" || fail "ci.yaml never calls ./.github/workflows/test-${name}.yaml"
}

check_workflows() {
  local wf name
  for wf in "${ROOT}"/.github/workflows/*.yaml; do
    [[ -e ${wf} ]] || continue
    name=$(basename "${wf}" .yaml)
    [[ ${name} == test-* ]] && continue
    grep -Eq '^[[:space:]]+workflow_call:' "${wf}" || continue
    check_tested "reusable workflow" "${name}"
  done
}

check_actions() {
  local dir
  for dir in "${ROOT}"/.github/actions/*/; do
    [[ -d ${dir} ]] || continue
    check_tested "action" "$(basename "${dir}")"
  done
}

check_areas() {
  [[ -f ${AREAS} ]] || return 0
  local area _
  while IFS=$'\t' read -r area _; do
    [[ -z ${area} || ${area} == "${SHARED_AREA}" ]] && continue
    grep -Eq "^[[:space:]]+${area}:[[:space:]]+\\$\\{\\{ steps\\.areas\\.outputs\\.${area} \\}\\}" "${CI}" ||
      fail "area '${area}' in ci/areas.tsv has no output in the changes job of ci.yaml"
  done < <(awk -F'\t' '!seen[$1]++' "${AREAS}")
}

main() {
  if [[ ! -f ${CI} ]]; then
    echo "error: ${CI} not found" >&2
    return 1
  fi
  check_workflows
  check_actions
  check_areas
  if [[ ${STATUS} -eq 0 ]]; then
    echo "ok: every reusable workflow and action has tests wired into ci.yaml"
  fi
  return "${STATUS}"
}

main "$@"

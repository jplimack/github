#!/usr/bin/env bash
# Every reusable workflow and composite action needs tests/<name>/, a test-<name>.yaml workflow,
# and a job in ci.yaml or a ci-*.yaml shard that calls it. Every area in ci/areas.tsv must be read by a job of
# one of those workflows as fromJSON(needs.changes.outputs.areas).<area>.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
readonly CI_DIR="${ROOT}/.github/workflows"
readonly AREAS="${ROOT}/ci/areas.tsv"
readonly SHARED_AREA=shared
STATUS=0

fail() {
  echo "error: $1" >&2
  STATUS=1
}

# check_tested <kind> <name> verifies the three pieces of testing for one workflow or action.
# ci_files prints the CI workflows: ci.yaml and every ci-*.yaml shard.
ci_files() {
  local f
  for f in "${CI_DIR}"/ci.yaml "${CI_DIR}"/ci-*.yaml; do
    [[ -e ${f} ]] && echo "${f}"
  done
  return 0
}

check_tested() {
  local kind=$1 name=$2
  [[ -d "${ROOT}/tests/${name}" ]] || fail "${kind} '${name}' has no tests/${name}/"
  [[ -f "${ROOT}/.github/workflows/test-${name}.yaml" ]] || fail "${kind} '${name}' has no .github/workflows/test-${name}.yaml"
  # shellcheck disable=SC2046 # the CI workflow list is words by construction
  grep -Fq "./.github/workflows/test-${name}.yaml" $(ci_files) || fail "no CI workflow (ci.yaml or ci-*.yaml) calls ./.github/workflows/test-${name}.yaml"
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
    # shellcheck disable=SC2046 # the CI workflow list is words by construction
    grep -Eq "outputs\\.areas\\)\\.${area}([^A-Za-z0-9-]|$)" $(ci_files) ||
      fail "area '${area}' in ci/areas.tsv is not read by any CI job (fromJSON(needs.changes.outputs.areas).${area})"
  done < <(awk -F'\t' '!seen[$1]++' "${AREAS}")
}

main() {
  if [[ ! -f ${CI_DIR}/ci.yaml ]]; then
    echo "error: ${CI_DIR}/ci.yaml not found" >&2
    return 1
  fi
  check_workflows
  check_actions
  check_areas
  if [[ ${STATUS} -eq 0 ]]; then
    echo "ok: every reusable workflow and action has tests wired into CI"
  fi
  return "${STATUS}"
}

main "$@"

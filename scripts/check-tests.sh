#!/usr/bin/env bash
# Every reusable workflow and composite action needs tests/<name>/ and a job in ci.yaml that runs it.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
readonly CI="${ROOT}/.github/workflows/ci.yaml"
STATUS=0

fail() {
  echo "error: $1" >&2
  STATUS=1
}

check_workflows() {
  local wf name
  for wf in "${ROOT}"/.github/workflows/*.yaml; do
    [[ -e ${wf} ]] || continue
    grep -Eq '^[[:space:]]+workflow_call:' "${wf}" || continue
    name=$(basename "${wf}" .yaml)
    [[ -d "${ROOT}/tests/${name}" ]] || fail "reusable workflow '${name}' has no tests/${name}/"
    grep -Fq "./.github/workflows/${name}.yaml" "${CI}" || fail "ci.yaml never calls ./.github/workflows/${name}.yaml"
  done
}

check_actions() {
  local dir name
  for dir in "${ROOT}"/.github/actions/*/; do
    [[ -d ${dir} ]] || continue
    name=$(basename "${dir}")
    [[ -d "${ROOT}/tests/${name}" ]] || fail "action '${name}' has no tests/${name}/"
    grep -Fq "./.github/actions/${name}" "${CI}" || fail "ci.yaml never uses ./.github/actions/${name}"
  done
}

main() {
  if [[ ! -f ${CI} ]]; then
    echo "error: ${CI} not found" >&2
    return 1
  fi
  check_workflows
  check_actions
  if [[ ${STATUS} -eq 0 ]]; then
    echo "ok: every reusable workflow and action has tests wired into ci.yaml"
  fi
  return "${STATUS}"
}

main "$@"

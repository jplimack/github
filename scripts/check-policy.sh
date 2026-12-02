#!/usr/bin/env bash
# Enforce the repo invariants that a linter does not: permissions, SHA pins, runner inputs.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
readonly SHA_PIN='@[0-9a-f]{40}[[:space:]]+#[[:space:]]*v[0-9]'
# shellcheck disable=SC2016 # a literal GitHub expression, not a shell expansion
readonly RUNS_ON_INPUT='${{ inputs.runs-on }}'
# Workflows whose runner label must be a literal: the Scorecard API rejects an expression (docs/scorecard.md).
readonly LITERAL_RUNNER_WORKFLOWS='scorecard.yaml'
STATUS=0

fail() {
  echo "error: $1" >&2
  STATUS=1
}

check_permissions() {
  local file=$1 rel=$2
  grep -Eq '^permissions:' "${file}" || fail "${rel} has no top-level permissions:"
}

# Third-party actions must be pinned to a full SHA with a version comment.
check_pins() {
  local file=$1 rel=$2 line ref
  while IFS= read -r line; do
    ref=${line#*uses:}
    ref=${ref# }
    case ${ref} in ./* | tx0tx/github/*) continue ;; esac
    if [[ ! ${ref} =~ ${SHA_PIN} ]]; then
      fail "${rel}: third-party 'uses: ${ref}' is not SHA-pinned with a # vX comment"
    fi
  done < <(grep -E '^[[:space:]-]*uses:' "${file}" || true)
}

# Reusable workflows must not hardcode a runner.
check_runner() {
  local file=$1 rel=$2 line value
  while IFS= read -r line; do
    value=${line#*runs-on:}
    value=${value# }
    # The input itself, or an expression that falls back to it (a per-target runner, for example).
    [[ ${value} == "${RUNS_ON_INPUT}" || ${value} == *'inputs.runs-on'* ]] || fail "${rel}: reusable workflow hardcodes runs-on: ${value}"
  done < <(grep -E '^[[:space:]]*runs-on:[[:space:]]*[^[:space:]]' "${file}" || true)
}

main() {
  local files=() f rel
  for f in "${ROOT}"/.github/workflows/*.yaml "${ROOT}"/.github/actions/*/action.yml; do
    [[ -e ${f} ]] && files+=("${f}")
  done

  for f in "${files[@]+"${files[@]}"}"; do
    rel=${f#"${ROOT}"/}
    if [[ ${f} == */.github/workflows/* ]]; then
      check_permissions "${f}" "${rel}"
    fi
    check_pins "${f}" "${rel}"
    if [[ $(basename "${f}") != test-* && " ${LITERAL_RUNNER_WORKFLOWS} " != *" $(basename "${f}") "* ]] && grep -Eq '^[[:space:]]+workflow_call:' "${f}"; then
      check_runner "${f}" "${rel}"
    fi
  done

  if [[ ${STATUS} -eq 0 ]]; then
    echo "ok: policy checks passed for ${#files[@]} files"
  fi
  return "${STATUS}"
}

main "$@"

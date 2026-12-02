#!/usr/bin/env bash
# Read the `needs` context as JSON on stdin. Pass when every job succeeded or was skipped,
# and fail when any job failed or was cancelled. When CI_GATE_DETECTOR names a job (a change-detection
# job whose skips decide what else was skipped), that job must also have succeeded: a broken detector
# must not make every test look skipped. Empty means no such job.
set -euo pipefail

readonly DETECTOR=${CI_GATE_DETECTOR:-}

usage() {
  echo 'usage: ci-gate.sh < needs.json' >&2
}

main() {
  if [[ $# -ne 0 ]]; then
    usage
    return 1
  fi
  local needs
  needs=$(cat)
  jq -e 'type == "object"' >/dev/null <<<"${needs}" || { echo "error: needs is not a JSON object" >&2; return 1; }

  if [[ -n ${DETECTOR} ]]; then
    local detector_result
    detector_result=$(jq -r --arg d "${DETECTOR}" '.[$d].result // "missing"' <<<"${needs}")
    if [[ ${detector_result} != success ]]; then
      echo "error: ${DETECTOR} was ${detector_result}, so skipped jobs cannot be trusted" >&2
      return 1
    fi
  fi

  local failed
  failed=$(jq -r 'to_entries[] | select(.value.result != "success" and .value.result != "skipped") | "\(.key)=\(.value.result)"' <<<"${needs}")
  if [[ -n ${failed} ]]; then
    echo "not successful:" >&2
    echo "${failed}" >&2
    return 1
  fi
  echo "ok: every job succeeded or was skipped"
}

main "$@"

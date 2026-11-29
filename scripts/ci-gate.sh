#!/usr/bin/env bash
# Read the `needs` context as JSON on stdin. Pass when every job succeeded or was skipped,
# and fail when any job failed, was cancelled, or when change detection itself did not succeed.
set -euo pipefail

readonly DETECTOR=changes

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

  local detector_result
  detector_result=$(jq -r --arg d "${DETECTOR}" '.[$d].result // "missing"' <<<"${needs}")
  if [[ ${detector_result} != success ]]; then
    echo "error: ${DETECTOR} was ${detector_result}, so skipped jobs cannot be trusted" >&2
    return 1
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

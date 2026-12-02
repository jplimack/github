#!/usr/bin/env bash
# Print the change-detection outputs for the running CI workflow, from the event payload GitHub provides.
# A pull request compares its base and head; a push compares before and after and runs everything (--all).
# Every CI workflow's `changes` job runs this, so the event handling lives once.
set -euo pipefail

main() {
  local here base head
  here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  : "${GITHUB_EVENT_NAME:?GITHUB_EVENT_NAME is required}" "${GITHUB_EVENT_PATH:?GITHUB_EVENT_PATH is required}" "${GITHUB_SHA:?GITHUB_SHA is required}"
  if [[ ${GITHUB_EVENT_NAME} == pull_request ]]; then
    base=$(jq -r '.pull_request.base.sha' "${GITHUB_EVENT_PATH}")
    head=$(jq -r '.pull_request.head.sha' "${GITHUB_EVENT_PATH}")
    "${here}/changes.sh" "${base}" "${head}"
  else
    base=$(jq -r '.before // ""' "${GITHUB_EVENT_PATH}")
    "${here}/changes.sh" "${base}" "${GITHUB_SHA}" --all
  fi
}

main "$@"

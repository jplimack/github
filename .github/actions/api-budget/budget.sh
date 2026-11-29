#!/usr/bin/env bash
# Print GitHub API rate-limit headroom for a job. `start` records the remaining core budget,
# `end` prints before/after, the budget the job used, and the call count the scripts reported.
# The rate_limit endpoint is free: it does not count against the limit.
set -euo pipefail

readonly STATE_VAR=JP_API_BUDGET_START

usage() {
  echo 'usage: budget.sh start|end [label]   (env: GH_TOKEN, API_CALLS, GITHUB_ENV, GITHUB_STEP_SUMMARY, GITHUB_OUTPUT)' >&2
}

# snapshot prints "<core remaining> <graphql remaining> <core limit> <core reset>" from one rate_limit call.
snapshot() {
  gh api rate_limit | jq -r '[.resources.core.remaining, .resources.graphql.remaining, .resources.core.limit, .resources.core.reset] | map(tostring) | join(" ")'
}

cmd_start() {
  local snap core gql
  snap=$(snapshot)
  read -r core gql _ _ <<<"${snap}"
  echo "${STATE_VAR}=${snap}" >>"${GITHUB_ENV:?GITHUB_ENV is required}"
  echo "api-budget: core/graphql remaining at start: ${core}/${gql}"
}

cmd_end() {
  local label=$1 snap start_core start_gql end_core end_gql limit reset used calls=${API_CALLS:-unreported}
  snap=$(snapshot)
  read -r end_core end_gql limit reset <<<"${snap}"
  if [[ -n ${!STATE_VAR:-} ]]; then
    read -r start_core start_gql _ _ <<<"${!STATE_VAR}"
  else
    start_core=${end_core}
    start_gql=${end_gql}
    echo "api-budget: no start snapshot; usage below is zero by construction" >&2
  fi
  used=$((start_core - end_core))
  [[ ${used} -ge 0 ]] || used=0
  {
    echo "### API budget: ${label}"
    echo
    echo "| | Before | After | Used |"
    echo "|---|---|---|---|"
    echo "| core (limit ${limit}) | ${start_core} | ${end_core} | ${used} |"
    echo "| graphql | ${start_gql} | ${end_gql} | $((start_gql - end_gql)) |"
    echo
    echo "Calls reported by scripts: ${calls}. Core limit resets at epoch ${reset}."
  } | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
  if [[ -n ${GITHUB_OUTPUT:-} ]]; then
    {
      echo "remaining=${end_core}"
      echo "used=${used}"
    } >>"${GITHUB_OUTPUT}"
  fi
}

main() {
  case ${1:-} in
    start) cmd_start ;;
    end) cmd_end "${2:-${GITHUB_JOB:-job}}" ;;
    *)
      usage
      return 1
      ;;
  esac
}

main "$@"

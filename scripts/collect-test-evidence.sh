#!/usr/bin/env bash
# Print the test-evidence predicate: what was tested for a commit and how it came out.
#   collect-test-evidence.sh --repo OWNER/NAME --sha SHA [--stage NAME=RESULT]... [--coverage PERCENT]
#                            [--fuzz-time TIME] [--tool NAME=VERSION]... [--run-url URL]
# Schema: docs/attestation-predicates.md. Prints JSON on stdout.
set -euo pipefail

readonly PREDICATE_TYPE=https://jplimack.github.io/github/predicates/test-evidence/v1

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 2
}

main() {
  local repo='' sha='' coverage='' fuzz='' run_url='' pair
  local -a stages=() tools=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --repo) repo=${2:?--repo needs a value}; shift 2 ;;
      --sha) sha=${2:?--sha needs a value}; shift 2 ;;
      --stage) stages+=("${2:?--stage needs a value}"); shift 2 ;;
      --tool) tools+=("${2:?--tool needs a value}"); shift 2 ;;
      --coverage) coverage=${2:?--coverage needs a value}; shift 2 ;;
      --fuzz-time) fuzz=${2:?--fuzz-time needs a value}; shift 2 ;;
      --run-url) run_url=${2:?--run-url needs a value}; shift 2 ;;
      --print-type) echo "${PREDICATE_TYPE}"; return 0 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${repo} && -n ${sha} ]] || { usage; return 2; }
  [[ -z ${coverage} || ${coverage} =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "coverage must be a number, got '${coverage}'"

  local stages_json='{}' tools_json='{}'
  for pair in "${stages[@]+"${stages[@]}"}"; do
    [[ ${pair} == *=* ]] || die "--stage needs NAME=RESULT, got '${pair}'"
    stages_json=$(jq -c --arg k "${pair%%=*}" --arg v "${pair#*=}" '. + {($k): $v}' <<<"${stages_json}")
  done
  for pair in "${tools[@]+"${tools[@]}"}"; do
    [[ ${pair} == *=* ]] || die "--tool needs NAME=VERSION, got '${pair}'"
    tools_json=$(jq -c --arg k "${pair%%=*}" --arg v "${pair#*=}" '. + {($k): $v}' <<<"${tools_json}")
  done

  jq -n --arg repo "${repo}" --arg sha "${sha}" --argjson stages "${stages_json}" --argjson tools "${tools_json}" \
    --arg coverage "${coverage}" --arg fuzz "${fuzz}" --arg run "${run_url}" '
    {
      schemaVersion: 1,
      repository: $repo,
      commit: $sha,
      stages: $stages,
      allPassed: ($stages | to_entries | all(.value == "success" or .value == "skipped")),
      coverage: (if $coverage == "" then null else ($coverage | tonumber) end),
      fuzzTime: (if $fuzz == "" then null else $fuzz end),
      tools: $tools,
      runUrl: (if $run == "" then null else $run end)
    }'
}

main "$@"

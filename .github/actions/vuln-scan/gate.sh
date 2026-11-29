#!/usr/bin/env bash
# Count findings by severity in a Trivy JSON report (printed as JSON) and fail when any finding is at or
# above the threshold. `none` never fails.
set -euo pipefail

readonly SEVERITIES='["UNKNOWN","LOW","MEDIUM","HIGH","CRITICAL"]'

usage() {
  echo 'usage: gate.sh <trivy.json> <UNKNOWN|LOW|MEDIUM|HIGH|CRITICAL|none>' >&2
}

counts() {
  jq -c --argjson order "${SEVERITIES}" '
    [.Results[]?.Vulnerabilities[]?.Severity] as $found
    | reduce $order[] as $s ({}; .[$s] = ($found | map(select(. == $s)) | length))
  ' "$1"
}

# blocked prints the number of findings at or above the threshold.
blocked() {
  jq --argjson order "${SEVERITIES}" --arg threshold "$2" '
    ($order | index($threshold)) as $min
    | [.Results[]?.Vulnerabilities[]?.Severity | . as $s | select(($order | index($s)) >= $min)] | length
  ' "$1"
}

main() {
  if [[ $# -ne 2 ]]; then
    usage
    return 1
  fi
  local report=$1 threshold=$2
  [[ -f ${report} ]] || { echo "error: ${report} not found" >&2; return 1; }
  counts "${report}"
  [[ ${threshold} == none ]] && return 0
  if [[ ${SEVERITIES} != *"\"${threshold}\""* ]]; then
    echo "error: fail-on-severity must be one of UNKNOWN LOW MEDIUM HIGH CRITICAL none, got '${threshold}'" >&2
    return 1
  fi
  local n
  n=$(blocked "${report}" "${threshold}")
  if [[ ${n} -gt 0 ]]; then
    echo "error: ${n} finding(s) at or above ${threshold}" >&2
    return 2
  fi
}

main "$@"

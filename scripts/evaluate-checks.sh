#!/usr/bin/env bash
# Decide whether the checks on a commit are done, from GraphQL statusCheckRollup context nodes on stdin
# (a JSON array of CheckRun and StatusContext nodes). Prints one JSON object:
#   {"result":"success|pending|failure","total":N,"pending":[...],"failed":[...],"missing":[...]}
# A re-run supersedes the earlier run of the same check name. success, neutral and skipped count as ok.
#   evaluate-checks.sh [--include GLOB]... [--exclude GLOB]... [--expect GLOB]... [--own-run ID] [--min-checks N]
# With --include only the checks matching a glob count; --exclude is applied after it.
set -euo pipefail

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

# glob_to_regex turns a shell glob (* and ?) into an anchored regular expression.
glob_to_regex() {
  local glob=$1 out='^' i c
  for ((i = 0; i < ${#glob}; i++)); do
    c=${glob:i:1}
    case ${c} in
      '*') out+='.*' ;;
      '?') out+='.' ;;
      '.' | '^' | '$' | '+' | '(' | ')' | '{' | '}' | '|' | '[' | ']' | "\\") out+="\\${c}" ;;
      *) out+=${c} ;;
    esac
  done
  printf '%s$' "${out}"
}

# regex_array prints a JSON array of the regexes for the given globs.
regex_array() {
  local glob
  for glob in "$@"; do
    glob_to_regex "${glob}"
    echo
  done | jq -R . | jq -s .
}

main() {
  local -a includes=() excludes=() expects=()
  local own_run=0 min_checks=1
  while [[ $# -gt 0 ]]; do
    case $1 in
      --include) includes+=("${2:?--include needs a value}"); shift 2 ;;
      --exclude) excludes+=("${2:?--exclude needs a value}"); shift 2 ;;
      --expect) expects+=("${2:?--expect needs a value}"); shift 2 ;;
      --own-run) own_run=${2:?--own-run needs a value}; shift 2 ;;
      --min-checks) min_checks=${2:?--min-checks needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ ${min_checks} =~ ^[0-9]+$ && ${own_run} =~ ^[0-9]+$ ]] || { echo "error: --min-checks and --own-run must be numbers" >&2; return 2; }

  local incl_json excl_json expect_json
  incl_json=$(regex_array "${includes[@]+"${includes[@]}"}")
  excl_json=$(regex_array "${excludes[@]+"${excludes[@]}"}")
  expect_json=$(regex_array "${expects[@]+"${expects[@]}"}")

  jq --argjson incl "${incl_json}" --argjson excl "${excl_json}" --argjson expect "${expect_json}" --argjson own "${own_run}" --argjson min "${min_checks}" '
    def state:
      if .kind == "check" then
        (if .status != "COMPLETED" then "pending"
         elif (.conclusion | IN("SUCCESS", "NEUTRAL", "SKIPPED")) then "success"
         else "failure" end)
      else
        (if .state == "SUCCESS" then "success"
         elif (.state | IN("PENDING", "EXPECTED")) then "pending"
         else "failure" end)
      end;
    map({
      name: (.name // .context),
      kind: (if .__typename == "CheckRun" then "check" else "status" end),
      status: .status, conclusion: .conclusion, state: .state,
      id: (.databaseId // 0),
      run: (.checkSuite.workflowRun.databaseId // 0)
    })
    | map(select($own == 0 or .run != $own))
    | map(select(($incl | length) == 0 or (.name as $n | ($incl | map(. as $re | $n | test($re)) | any))))
    | map(select(.name as $n | ($excl | map(. as $re | $n | test($re)) | any) | not))
    | group_by(.name) | map(max_by(.id))
    | map(. + {verdict: state}) as $checks
    | ($checks | map(select(.verdict == "failure") | .name) | sort) as $failed
    | ($checks | map(select(.verdict == "pending") | .name) | sort) as $pending
    | ($expect | map(. as $re | select(($checks | map(.name | test($re)) | any) | not))) as $missing
    | {
        result: (if ($failed | length) > 0 then "failure"
                 elif ($pending | length) > 0 or ($missing | length) > 0 or ($checks | length) < $min then "pending"
                 else "success" end),
        total: ($checks | length), pending: $pending, failed: $failed, missing: $missing
      }'
}

main "$@"

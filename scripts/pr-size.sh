#!/usr/bin/env bash
# Advisory PR size check.
#   pr-size.sh body <lines> <files> <threshold>   print the comment body, or nothing when within the threshold
#   pr-size.sh run                                fetch the PR, count changed lines, write step outputs
# run reads PR_NUMBER, BASE_REF, THRESHOLD and optionally EXCLUDE_GLOBS (one per line), GH_TOKEN, GITHUB_OUTPUT.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

cmd_body() {
  [[ $# -eq 3 ]] || { usage; return 2; }
  local lines=$1 files=$2 threshold=$3
  [[ ${lines} =~ ^[0-9]+$ && ${files} =~ ^[0-9]+$ && ${threshold} =~ ^[0-9]+$ ]] || {
    echo "error: lines, files and threshold must be numbers" >&2
    return 2
  }
  if ((lines <= threshold)); then
    return 0
  fi
  cat <<EOF2
### PR size: over the target

This pull request changes **${lines}** lines in **${files}** files (lockfiles and generated files excluded). The target is **${threshold}** lines, so it is **$((lines - threshold))** over.

Smaller, grouped PRs are reviewed faster and are easier to revert. Consider splitting it in dependency order: land the groundwork first, then the change that uses it. This is advisory and does not block merging.
EOF2
}

cmd_run() {
  local pr=${PR_NUMBER:?PR_NUMBER is required} base_ref=${BASE_REF:?BASE_REF is required} threshold=${THRESHOLD:-500}
  local work
  work=$(mktemp -d)
  trap 'rm -rf "${work}"' EXIT
  mkdir "${work}/repo"
  (cd "${work}/repo" && "${SCRIPT_DIR}/fetch-pr.sh" "${pr}" "${base_ref}")

  local -a args=()
  local glob
  while IFS= read -r glob; do
    [[ -z ${glob} ]] || args+=(--exclude "${glob}")
  done <<<"${EXCLUDE_GLOBS:-}"

  local lines=0 counted=0 key value
  while IFS='=' read -r key value; do
    case ${key} in
      lines) lines=${value} ;;
      counted-files) counted=${value} ;;
    esac
  done < <(cd "${work}/repo" && "${SCRIPT_DIR}/diff-stats.sh" --summary "${args[@]+"${args[@]}"}" refs/jp/base refs/jp/head)

  local body over=false
  body=$(cmd_body "${lines}" "${counted}" "${threshold}")
  [[ -z ${body} ]] || over=true
  {
    echo "lines=${lines}"
    echo "files=${counted}"
    echo "over=${over}"
    echo "body<<JP_EOF"
    echo "${body}"
    echo "JP_EOF"
  } >>"${GITHUB_OUTPUT:-/dev/stdout}"
}

main() {
  local sub=${1:-}
  shift || true
  case ${sub} in
    body) cmd_body "$@" ;;
    run) cmd_run ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

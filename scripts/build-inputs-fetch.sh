#!/usr/bin/env bash
# Network side of build-inputs.sh, kept apart so tests can replace it. Uses git, not the REST API.
#   build-inputs-fetch.sh resolve <owner/repo> <ref>        prints the commit SHA the ref points at
#   build-inputs-fetch.sh file <owner/repo> <sha> <path>    prints the file at that commit
set -euo pipefail

readonly HOST=${BUILD_INPUTS_HOST:-https://github.com}
readonly CACHE_ROOT=${BUILD_INPUTS_CACHE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jp-build-inputs}

usage() {
  echo 'usage: build-inputs-fetch.sh resolve <owner/repo> <ref> | file <owner/repo> <sha> <path>' >&2
}

# resolve prefers the peeled commit of an annotated tag over the tag object.
resolve() {
  local repo=$1 ref=$2 sha
  sha=$(git ls-remote "${HOST}/${repo}.git" "refs/tags/${ref}^{}" "refs/tags/${ref}" "refs/heads/${ref}" |
    awk 'NR == 1 { print $1 }')
  [[ -n ${sha} ]] || { echo "error: ${repo}@${ref} not found" >&2; return 1; }
  echo "${sha}"
}

file() {
  local repo=$1 sha=$2 path=$3 dir="${CACHE_ROOT}/${1//\//_}-${2}"
  if [[ ! -d ${dir} ]]; then
    mkdir -p "${dir}"
    git -C "${dir}" init -q
    git -C "${dir}" fetch -q --depth 1 "${HOST}/${repo}.git" "${sha}"
  fi
  git -C "${dir}" show "FETCH_HEAD:${path}"
}

main() {
  case ${1:-} in
    resolve) [[ $# -eq 3 ]] || { usage; return 2; }; resolve "$2" "$3" ;;
    file) [[ $# -eq 4 ]] || { usage; return 2; }; file "$2" "$3" "$4" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

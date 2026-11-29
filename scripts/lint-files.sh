#!/usr/bin/env bash
# List the tracked files a linter should check, as ./relative paths, one per line.
#   lint-files.sh <linter> <workdir> [base-sha]
# With a base sha only files added, copied, modified or renamed since that commit are listed.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

# matches <linter> <path> succeeds when the linter checks this kind of file.
matches() {
  local name=${2##*/}
  case $1 in
    shellcheck | shfmt) [[ ${name} == *.sh || ${name} == *.bash ]] ;;
    yamllint) [[ ${name} == *.yaml || ${name} == *.yml ]] ;;
    hadolint) [[ ${name} == Dockerfile || ${name} == Dockerfile.* || ${name} == *.Dockerfile ]] ;;
    markdownlint) [[ ${name} == *.md ]] ;;
    *) true ;;
  esac
}

main() {
  [[ $# -ge 2 && $# -le 3 ]] || { usage; return 2; }
  local linter=$1 workdir=$2 base=${3:-} path
  local git_args=(-C "${workdir}")
  "${SCRIPT_DIR}/lint-tool.sh" meta "${linter}" >/dev/null
  while IFS= read -r -d '' path; do
    [[ ${path} != *$'\n'* ]] || { echo "warning: skipping '${path//$'\n'/ }': newline in name" >&2; continue; }
    if matches "${linter}" "${path}"; then
      printf './%s\n' "${path}"
    fi
  done < <(
    if [[ -n ${base} ]]; then
      git "${git_args[@]}" diff --name-only --relative --diff-filter=ACMR -z "${base}" HEAD -- .
    else
      git "${git_args[@]}" ls-files -z -- .
    fi
  )
}

main "$@"

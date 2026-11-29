#!/usr/bin/env bash
# Fail unless the title is a conventional commit; release-please reads squash-merge titles.
set -euo pipefail

readonly TYPES='feat|fix|perf|refactor|test|build|ci|chore|docs|style|revert'
readonly PATTERN="^(${TYPES})(\\([a-z0-9._/-]+\\))?!?: .+"

usage() {
  echo 'usage: check-pr-title.sh "<pull request title>"' >&2
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  local title=$1
  if [[ ${title} =~ ${PATTERN} ]]; then
    echo "ok: ${title}"
    return 0
  fi
  echo "error: PR title is not a conventional commit: '${title}'" >&2
  echo "expected: <type>(<scope>)?!?: <description>, type one of ${TYPES//|/, }" >&2
  return 1
}

main "$@"

#!/usr/bin/env bash
# Turn linter output lines of the form "file:line:col: message" into GitHub error annotations.
# Reads stdin, writes workflow commands to stdout; lines in another shape are ignored.
set -euo pipefail

readonly FINDING_RE='^([^:[:space:]][^:]*):([0-9]+):([0-9]+): (.*)$'

# escape applies the workflow-command escaping for message data.
escape() {
  local s=$1
  s=${s//'%'/'%25'}
  s=${s//$'\r'/'%0D'}
  printf '%s' "${s}"
}

main() {
  local line
  while IFS= read -r line || [[ -n ${line} ]]; do
    if [[ ${line} =~ ${FINDING_RE} ]]; then
      printf '::error file=%s,line=%s,col=%s::%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "$(escape "${BASH_REMATCH[4]}")"
    fi
  done
}

main "$@"

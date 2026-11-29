#!/usr/bin/env bash
# Print a sticky comment body: a hidden marker line for the key, then the body.
set -euo pipefail

readonly KEY_PATTERN='^[a-z0-9][a-z0-9-]*$'

usage() {
  echo 'usage: render.sh <key> <body>' >&2
}

main() {
  if [[ $# -ne 2 ]]; then
    usage
    return 1
  fi
  local key=$1 body=$2
  if [[ ! ${key} =~ ${KEY_PATTERN} ]]; then
    echo "error: key '${key}' must match ${KEY_PATTERN}" >&2
    return 1
  fi
  printf '<!-- jp:%s -->\n%s\n' "${key}" "${body}"
}

main "$@"

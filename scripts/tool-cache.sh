#!/usr/bin/env bash
# Cache policy for the tool-cache action: the key scheme and when saving is allowed.
#   tool-cache.sh key <tool> <os> <arch> <version> [hash]   -> jp-<tool>-<os>-<arch>-<version>-<hash>
#   tool-cache.sh can-save <event> <ref> <default-branch>   -> prints true or false
#   tool-cache.sh refuse-release <event> <ref>              -> exits 1 in a release or tag run
set -euo pipefail

readonly PART_RE='^[a-z0-9][a-z0-9._-]*$'
readonly NO_HASH=nohash

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

cmd_key() {
  [[ $# -ge 4 && $# -le 5 ]] || { usage; return 2; }
  local part parts=() hash=${5:-}
  for part in "$1" "$2" "$3" "$4"; do
    part=$(tr '[:upper:]' '[:lower:]' <<<"${part}")
    [[ ${part} =~ ${PART_RE} ]] || die "key part '${part}' must be lowercase letters, digits, dot, dash or underscore"
    parts+=("${part}")
  done
  [[ -n ${hash} ]] || hash=${NO_HASH}
  [[ ${hash} =~ ${PART_RE} ]] || die "hash '${hash}' is not a valid key part"
  echo "jp-${parts[0]}-${parts[1]}-${parts[2]}-${parts[3]}-${hash}"
}

cmd_can_save() {
  [[ $# -eq 3 ]] || { usage; return 2; }
  local event=$1 ref=$2 default=$3
  case ${event} in
    pull_request | pull_request_target | release) echo false; return 0 ;;
  esac
  if [[ -n ${default} && ${ref} == "refs/heads/${default}" ]]; then echo true; else echo false; fi
}

cmd_refuse_release() {
  [[ $# -eq 2 ]] || { usage; return 2; }
  if [[ $1 == release || $2 == refs/tags/* ]]; then
    die "tool-cache must not be used in release or tag jobs: a poisoned cache would taint the attested build"
  fi
}

main() {
  local sub=${1:-}
  [[ $# -gt 0 ]] && shift
  case ${sub} in
    key) cmd_key "$@" ;;
    can-save) cmd_can_save "$@" ;;
    refuse-release) cmd_refuse_release "$@" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

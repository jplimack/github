#!/usr/bin/env bash
# Resolve the actionlint config for the actionlint workflow.
#   actionlint-config.sh <shared|local|merged> <shared-file> <local-file> <out-file>
# shared: the shared file as is. local: the caller's file as is (it must exist).
# merged: the shared file deep-merged with the caller's; maps merge by key, lists are
# concatenated without duplicates. A missing local file in merged mode yields the shared file.
set -euo pipefail

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

require_yq() {
  command -v yq >/dev/null 2>&1 || die "yq (mikefarah, v4) is required"
  yq --version 2>&1 | grep -q 'mikefarah' || die "the yq on PATH is not mikefarah/yq v4"
}

merge() { # shared local out
  require_yq
  # shellcheck disable=SC2016 # $item is a yq variable, not a shell one
  yq eval-all '. as $item ireduce ({}; . *+ $item) | (.. | select(tag == "!!seq")) |= unique' "$1" "$2" >"$3"
}

main() {
  [[ $# -eq 4 ]] || { usage; return 2; }
  local mode=$1 shared=$2 local_file=$3 out=$4
  [[ -f ${shared} ]] || die "shared config ${shared} not found"
  case ${mode} in
    shared) cp "${shared}" "${out}" ;;
    local)
      [[ -f ${local_file} ]] || die "config is 'local' but ${local_file} does not exist"
      cp "${local_file}" "${out}"
      ;;
    merged)
      if [[ -f ${local_file} ]]; then merge "${shared}" "${local_file}" "${out}"; else cp "${shared}" "${out}"; fi
      ;;
    *) die "config must be shared, local or merged, got '${mode}'" ;;
  esac
}

main "$@"

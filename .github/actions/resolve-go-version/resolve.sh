#!/usr/bin/env bash
# Print the Go version a go.mod asks for: the toolchain line if present, else the go line.
set -euo pipefail

usage() {
  echo 'usage: resolve.sh path/to/go.mod' >&2
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  local file=$1
  if [[ ! -f ${file} ]]; then
    echo "error: ${file} not found" >&2
    return 1
  fi

  local toolchain='' directive='' key value _
  while read -r key value _; do
    if [[ ${key} == toolchain && ${value} != default && -z ${toolchain} ]]; then
      toolchain=${value#go}
    elif [[ ${key} == go && -z ${directive} ]]; then
      directive=${value}
    fi
  done <"${file}"

  local version=${toolchain:-${directive}}
  if [[ -z ${version} ]]; then
    echo "error: no go or toolchain line in ${file}" >&2
    return 1
  fi
  printf '%s\n' "${version}"
}

main "$@"

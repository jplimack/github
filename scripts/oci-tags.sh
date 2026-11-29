#!/usr/bin/env bash
# Print the tags to promote an OCI artifact to, one per line, from a semantic version.
#   oci-tags.sh <version> [--latest]
# 1.2.3 gives 1.2.3, 1.2 and 1 (and latest with --latest). A pre-release such as 1.2.3-rc.1 gets only its full
# tag, never the floating ones or latest. A leading v is dropped; "+" in build metadata becomes "_" because OCI
# tags cannot contain it.
set -euo pipefail

readonly SEMVER='^v?([0-9]+)\.([0-9]+)\.([0-9]+)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" >&2
}

main() {
  local version='' latest=false
  while [[ $# -gt 0 ]]; do
    case $1 in
      --latest) latest=true; shift ;;
      -h | --help) usage; return 0 ;;
      -*) usage; return 2 ;;
      *) [[ -z ${version} ]] || { usage; return 2; }; version=$1; shift ;;
    esac
  done
  [[ -n ${version} ]] || { usage; return 2; }
  if [[ ! ${version} =~ ${SEMVER} ]]; then
    echo "error: '${version}' is not a semantic version" >&2
    return 1
  fi
  local major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]} patch=${BASH_REMATCH[3]} pre=${BASH_REMATCH[4]} build=${BASH_REMATCH[5]}
  local full="${major}.${minor}.${patch}${pre}${build//+/_}"
  echo "${full}"
  if [[ -z ${pre} ]]; then
    echo "${major}.${minor}"
    echo "${major}"
    ! ${latest} || echo latest
  fi
}

main "$@"

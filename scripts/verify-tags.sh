#!/usr/bin/env bash
# Fail unless vX, vX.Y and vX.Y.Z all resolve to the same commit.
set -euo pipefail

usage() {
  echo 'usage: verify-tags.sh vX.Y.Z' >&2
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  local version=$1
  if [[ ! ${version} =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "error: '${version}' is not vMAJOR.MINOR.PATCH" >&2
    return 1
  fi
  local major="v${BASH_REMATCH[1]}" minor="v${BASH_REMATCH[1]}.${BASH_REMATCH[2]}"

  local want
  want=$(git rev-parse "refs/tags/${version}^{commit}")
  local status=0 tag got
  for tag in "${major}" "${minor}"; do
    got=$(git rev-parse -q --verify "refs/tags/${tag}^{commit}" || echo missing)
    if [[ ${got} != "${want}" ]]; then
      echo "error: ${tag} is ${got}, expected ${want} (${version})" >&2
      status=1
    fi
  done
  if [[ ${status} -eq 0 ]]; then
    echo "ok: ${major}, ${minor} and ${version} resolve to ${want}"
  fi
  return "${status}"
}

main "$@"

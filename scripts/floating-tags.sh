#!/usr/bin/env bash
# Point vX and vX.Y at an existing vX.Y.Z tag and push them. Floating tags only move forward.
set -euo pipefail

usage() {
  echo 'usage: floating-tags.sh vX.Y.Z [remote]' >&2
}

tag_commit() {
  git rev-parse -q --verify "refs/tags/${1}^{commit}"
}

main() {
  if [[ $# -lt 1 || $# -gt 2 ]]; then
    usage
    return 1
  fi
  local version=$1 remote=${2:-origin}
  if [[ ! ${version} =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "error: '${version}' is not vMAJOR.MINOR.PATCH" >&2
    return 1
  fi
  local major="v${BASH_REMATCH[1]}" minor="v${BASH_REMATCH[1]}.${BASH_REMATCH[2]}"

  local target
  if ! target=$(tag_commit "${version}"); then
    echo "error: tag ${version} does not exist locally" >&2
    return 1
  fi

  local floating current
  for floating in "${major}" "${minor}"; do
    if current=$(tag_commit "${floating}") && ! git merge-base --is-ancestor "${current}" "${target}"; then
      echo "error: ${floating} is not an ancestor of ${version}; refusing to move it backwards" >&2
      return 1
    fi
  done

  git tag --force "${major}" "${target}"
  git tag --force "${minor}" "${target}"
  git push --force "${remote}" "refs/tags/${major}" "refs/tags/${minor}"
  echo "moved ${major} and ${minor} to ${version}"
}

main "$@"

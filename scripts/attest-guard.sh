#!/usr/bin/env bash
# Decide whether this run may sign attestations. Signing is allowed on a push to the default branch, a tag,
# a release, or a manual run on one of those; never for fork PRs or pull_request_target. A same-repo
# pull_request may sign only in test mode, for throwaway artifacts.
#   env: EVENT REF DEFAULT_BRANCH REPOSITORY HEAD_REPOSITORY MODE (production|test)
set -euo pipefail

die() {
  echo "error: $1" >&2
  exit 1
}

main() {
  local event=${EVENT:?EVENT is required} ref=${REF:?REF is required}
  local default_branch=${DEFAULT_BRANCH:?DEFAULT_BRANCH is required}
  local repository=${REPOSITORY:?REPOSITORY is required} head_repository=${HEAD_REPOSITORY:-} mode=${MODE:-production}
  case ${mode} in production | test) ;; *) die "MODE must be production or test, got '${mode}'" ;; esac

  case ${event} in
    push | release | workflow_dispatch | schedule)
      if [[ ${ref} == "refs/heads/${default_branch}" || ${ref} == refs/tags/* ]]; then
        echo "signing allowed: ${event} on ${ref}"
        return 0
      fi
      die "signing is only allowed on ${default_branch} or a tag, not ${ref}"
      ;;
    pull_request)
      [[ ${mode} == test ]] || die "pull requests never sign unless mode is test (for throwaway artifacts)"
      [[ -n ${head_repository} && ${head_repository} == "${repository}" ]] || die "fork pull requests never sign"
      echo "signing allowed: test mode on a same-repository pull request"
      return 0
      ;;
    *) die "signing is not allowed for the ${event} event" ;;
  esac
}

main "$@"

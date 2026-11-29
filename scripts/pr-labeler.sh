#!/usr/bin/env bash
# Entry point of the pr-labeler workflow: fetch the PR with git, compute its labels, apply them.
# Nothing from the pull request is checked out or executed; it is only fetched and diffed.
#
#   env (required): PR_NUMBER, BASE_REF, GITHUB_REPOSITORY (or REMOTE_URL), GH_TOKEN
#   env (optional): AREAS_FILE (path in the base branch, default: config/pr-areas.tsv of this repo),
#                   SIZE_XS SIZE_S SIZE_M SIZE_L, EXCLUDE_GLOBS (newline separated),
#                   TYPE_LABELS=true, BREAKING_LABEL=true, DRY_RUN=true
#   output: labels and api-calls in $GITHUB_OUTPUT when set
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly DEFAULT_AREAS="${SCRIPT_DIR}/../config/pr-areas.tsv"
readonly BASE_MANAGED="size/ complexity/ area/"

main() {
  local pr=${PR_NUMBER:?PR_NUMBER is required} base_ref=${BASE_REF:?BASE_REF is required}
  work=$(mktemp -d) # global so the EXIT trap can still see it
  readonly work
  trap 'rm -rf "${work}"' EXIT
  mkdir "${work}/repo"

  (cd "${work}/repo" && "${SCRIPT_DIR}/fetch-pr.sh" "${pr}" "${base_ref}")

  # A caller's area map is read from the base branch, never from the pull request.
  local areas=${DEFAULT_AREAS}
  if [[ -n ${AREAS_FILE:-} ]]; then
    areas="${work}/areas.tsv"
    git -C "${work}/repo" show "refs/jp/base:${AREAS_FILE}" >"${areas}"
  fi

  local -a args=(--base refs/jp/base --head refs/jp/head --areas "${areas}")
  [[ -z ${SIZE_XS:-} ]] || args+=(--size-xs "${SIZE_XS}")
  [[ -z ${SIZE_S:-} ]] || args+=(--size-s "${SIZE_S}")
  [[ -z ${SIZE_M:-} ]] || args+=(--size-m "${SIZE_M}")
  [[ -z ${SIZE_L:-} ]] || args+=(--size-l "${SIZE_L}")
  local glob managed=${BASE_MANAGED}
  while IFS= read -r glob; do
    [[ -z ${glob} ]] || args+=(--exclude "${glob}")
  done <<<"${EXCLUDE_GLOBS:-}"
  if [[ ${TYPE_LABELS:-false} == true ]]; then
    args+=(--types)
    managed+=" type/"
  fi
  [[ ${BREAKING_LABEL:-false} != true ]] || args+=(--breaking)

  (cd "${work}/repo" && "${SCRIPT_DIR}/pr-labels.sh" compute "${args[@]}") >"${work}/desired"
  echo "desired labels:"
  cat "${work}/desired"
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "labels=$(paste -sd, "${work}/desired")" >>"${GITHUB_OUTPUT}"

  local -a apply_args=(--desired "${work}/desired" --managed "${managed}")
  [[ ${DRY_RUN:-false} != true ]] || apply_args+=(--dry-run)
  "${SCRIPT_DIR}/apply-labels.sh" "${apply_args[@]}"
}

main "$@"

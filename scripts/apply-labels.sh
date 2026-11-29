#!/usr/bin/env bash
# Apply the desired labels to a pull request with one read and at most one write.
#
#   apply-labels.sh --desired FILE --managed "size/ complexity/" [--dry-run]
#   env: GH_TOKEN, GITHUB_REPOSITORY, PR_NUMBER, optionally GITHUB_OUTPUT
#
# Read:  one GraphQL query returns the PR's labels and the repository's labels that contain a "/".
# Write: nothing when the managed labels already match; otherwise one PUT of the full label set
#        (current labels, minus stale managed ones, plus new ones). Labels that do not exist yet are
#        created first with a color, once; later runs create nothing.
# Prints the number of API calls it made and writes it to $GITHUB_OUTPUT as api-calls.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly PR_LABELS="${SCRIPT_DIR}/pr-labels.sh"
readonly LABEL_PAGE=100
# shellcheck disable=SC2016 # GraphQL variables, not shell expansions
readonly QUERY='query($owner:String!,$name:String!,$number:Int!,$page:Int!){repository(owner:$owner,name:$name){pullRequest(number:$number){labels(first:$page){nodes{name}}}labels(first:$page,query:"/"){nodes{name}}}}'

CALLS=0

usage() {
  echo 'usage: apply-labels.sh --desired FILE --managed "PREFIX PREFIX" [--dry-run]   (env: GH_TOKEN, GITHUB_REPOSITORY, PR_NUMBER)' >&2
}

report_calls() {
  echo "api-calls=${CALLS}"
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "api-calls=${CALLS}" >>"${GITHUB_OUTPUT}"
}

# create_label <name> POSTs a label with its color; an existing label (422) is not an error.
create_label() {
  local name=$1 color
  color=$("${PR_LABELS}" color "${name}")
  CALLS=$((CALLS + 1))
  gh api -X POST "repos/${GITHUB_REPOSITORY}/labels" -f name="${name}" -f color="${color}" >/dev/null ||
    echo "warning: could not create label ${name} (it may already exist)" >&2
}

main() {
  local desired='' managed='' dry_run=false
  while [[ $# -gt 0 ]]; do
    case $1 in
      --desired) desired=${2:?}; shift 2 ;;
      --managed) managed=${2-}; shift 2 ;;
      --dry-run) dry_run=true; shift ;;
      *) usage; return 1 ;;
    esac
  done
  [[ -f ${desired} ]] || { usage; return 1; }
  local repo=${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required} pr=${PR_NUMBER:?PR_NUMBER is required}

  work=$(mktemp -d) # global so the EXIT trap can still see it
  readonly work
  trap 'rm -rf "${work}"' EXIT

  CALLS=$((CALLS + 1))
  gh api graphql -f query="${QUERY}" -F owner="${repo%%/*}" -F name="${repo#*/}" -F number="${pr}" -F page="${LABEL_PAGE}" >"${work}/response.json"
  jq -r '.data.repository.pullRequest.labels.nodes[].name' "${work}/response.json" >"${work}/current"
  jq -r '.data.repository.labels.nodes[].name' "${work}/response.json" >"${work}/existing"

  local changes
  changes=$("${PR_LABELS}" diff --current "${work}/current" --desired "${desired}" --managed "${managed}")
  if [[ -z ${changes} ]]; then
    echo "labels already up to date"
    report_calls
    return 0
  fi
  echo "label changes:"
  echo "${changes}"
  if ${dry_run}; then
    echo "dry run: no labels written"
    report_calls
    return 0
  fi

  local line name
  while IFS= read -r line; do
    name=${line#+}
    [[ ${line} == +* ]] && ! grep -Fxq -- "${name}" "${work}/existing" && create_label "${name}"
  done <<<"${changes}"

  # The final set is the current labels minus the removals plus the additions.
  local final
  final=$(jq -Rn --arg changes "${changes}" '
    [inputs] as $current
    | ($changes | split("\n") | map(select(startswith("-")) | .[1:])) as $remove
    | ($changes | split("\n") | map(select(startswith("+")) | .[1:])) as $add
    | {labels: (($current - $remove) + $add | unique)}' <"${work}/current")
  CALLS=$((CALLS + 1))
  gh api -X PUT "repos/${repo}/issues/${pr}/labels" --input - <<<"${final}" >/dev/null
  report_calls
}

main "$@"

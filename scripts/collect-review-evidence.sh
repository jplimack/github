#!/usr/bin/env bash
# Print the review-evidence predicate for a commit: the pull request it came from, who merged it, who approved
# it, whether the required approvals were met, and how the checks came out. Two API calls: one GraphQL query and
# one REST call for the branch rules. A commit with no pull request says so instead of inventing approvals.
#   collect-review-evidence.sh --repo OWNER/NAME --sha SHA [--base-branch BRANCH]
# env: GH_TOKEN, GH_BIN (gh). Schema: docs/attestation-predicates.md.
set -euo pipefail

readonly PREDICATE_TYPE=https://jplimack.github.io/github/predicates/review-evidence/v1
# shellcheck disable=SC2016 # the $ signs are GraphQL variables, not shell expansions
readonly QUERY='query($owner:String!,$name:String!,$oid:GitObjectID!){repository(owner:$owner,name:$name){object(oid:$oid){... on Commit{associatedPullRequests(first:1){nodes{number url mergedAt baseRefName mergedBy{login} reviews(last:100){nodes{state submittedAt author{login}}}}} statusCheckRollup{contexts(first:100){nodes{__typename ... on CheckRun{name status conclusion} ... on StatusContext{context state}}}}}}}}'

die() {
  echo "collect-review-evidence: $*" >&2
  exit 1
}

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

main() {
  local repo='' sha='' base_branch=''
  while [[ $# -gt 0 ]]; do
    case $1 in
      --repo) repo=${2:?--repo needs a value}; shift 2 ;;
      --sha) sha=${2:?--sha needs a value}; shift 2 ;;
      --base-branch) base_branch=${2:?--base-branch needs a value}; shift 2 ;;
      --print-type) echo "${PREDICATE_TYPE}"; return 0 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${repo} && -n ${sha} ]] || { usage; return 2; }
  local gh=${GH_BIN:-gh} owner=${repo%%/*} name=${repo#*/}

  local page
  page=$("${gh}" api graphql -f "query=${QUERY}" -F "owner=${owner}" -F "name=${name}" -F "oid=${sha}") ||
    die "the GraphQL call for ${repo}@${sha} failed: ${page}"
  jq -e '.data.repository.object != null' <<<"${page}" >/dev/null 2>&1 ||
    die "the GraphQL call for ${repo}@${sha} returned no commit: ${page:0:300}"
  local pr
  pr=$(jq -c '.data.repository.object.associatedPullRequests.nodes[0] // null' <<<"${page}")

  [[ -n ${base_branch} || ${pr} == null ]] || base_branch=$(jq -r '.baseRefName' <<<"${pr}")
  local rules='[]' calls=1 rules_error=''
  if [[ -n ${base_branch} ]]; then
    calls=2
    # gh prints an error body to stdout and exits non-zero, so the body is only trusted on success and only
    # when it is a JSON array. Anything else leaves the required approvals unknown, with the reason in the note.
    if rules=$("${gh}" api "repos/${repo}/rules/branches/${base_branch}" 2>/dev/null) && jq -e 'type == "array"' <<<"${rules}" >/dev/null 2>&1; then
      :
    else
      rules_error=$(jq -r '.message // empty' <<<"${rules}" 2>/dev/null | head -c 200 || true)
      rules_error=${rules_error:-no usable answer}
      rules='[]'
    fi
  fi
  echo "collect-review-evidence: ${calls} API call(s)" >&2

  jq -n --arg repo "${repo}" --arg sha "${sha}" --argjson page "${page}" --argjson pr "${pr}" --argjson rules "${rules}" --arg rules_error "${rules_error}" '
    def latest_approvals:
      (.reviews.nodes // [])
      | map(select(.author != null))
      | group_by(.author.login)
      | map(max_by(.submittedAt))
      | map(select(.state == "APPROVED") | {login: .author.login, submittedAt: .submittedAt})
      | sort_by(.login);
    def check_result:
      if .__typename == "CheckRun" then
        {name: .name, result: (if .status != "COMPLETED" then "pending"
                               elif (.conclusion | IN("SUCCESS", "NEUTRAL", "SKIPPED")) then "success"
                               else "failure" end)}
      else
        {name: .context, result: (if .state == "SUCCESS" then "success"
                                  elif (.state | IN("PENDING", "EXPECTED")) then "pending"
                                  else "failure" end)}
      end;
    ($rules | map(select(.type == "pull_request") | .parameters.required_approving_review_count) | first // null) as $required
    | ($pr | if . == null then [] else latest_approvals end) as $approvals
    | {
        schemaVersion: 1,
        repository: $repo,
        commit: $sha,
        pullRequest: (if $pr == null then null else {number: $pr.number, url: $pr.url, baseRef: $pr.baseRefName, mergedAt: $pr.mergedAt, mergedBy: ($pr.mergedBy.login // null)} end),
        approvals: $approvals,
        requiredApprovals: $required,
        approvalsMet: (if $required == null then null else (($approvals | length) >= $required) end),
        checks: ((($page.data.repository.object.statusCheckRollup.contexts.nodes) // []) | map(check_result) | sort_by(.name)),
        note: ([(if $pr == null then "no pull request is associated with this commit" else empty end),
                (if $required == 0 then "the branch requires no approvals" else empty end),
                (if $rules_error != "" then "the branch rules could not be read (" + $rules_error + "), so the required approvals are unknown" else empty end)]
               | if length == 0 then null else join("; ") end)
      }'
}

main "$@"

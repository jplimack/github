#!/usr/bin/env bash
# Fetch a pull request and its base branch into refs/jp/head and refs/jp/base of the current directory
# (created with `git init` when it is not a repository yet). Nothing is checked out, so PR code never
# lands in the working tree and this is safe under pull_request_target. Works for forks through
# refs/pull/<n>/head. History is fetched treeless (no blobs): merge-base works and `git diff --numstat`
# downloads only the blobs of changed files. Git protocol only, no REST calls.
set -euo pipefail

readonly HEAD_REF=refs/jp/head
readonly BASE_REF=refs/jp/base

usage() {
  echo 'usage: fetch-pr.sh PR_NUMBER BASE_BRANCH   (env: GH_TOKEN, GITHUB_SERVER_URL, GITHUB_REPOSITORY or REMOTE_URL)' >&2
}

# auth_header prints the git config that authenticates github.com HTTPS requests, if a token is set.
auth_header() {
  [[ -n ${GH_TOKEN:-} ]] || return 0
  printf 'AUTHORIZATION: basic %s' "$(printf 'x-access-token:%s' "${GH_TOKEN}" | base64 | tr -d '\n')"
}

main() {
  [[ $# -eq 2 ]] || { usage; return 1; }
  local pr=$1 base_branch=$2
  [[ ${pr} =~ ^[0-9]+$ ]] || { echo "error: PR number must be numeric: ${pr}" >&2; return 1; }
  local url=${REMOTE_URL:-${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:?GITHUB_REPOSITORY or REMOTE_URL is required}}

  [[ -d .git ]] || git init -q .
  local header
  header=$(auth_header)
  local -a git_cmd=(git)
  [[ -z ${header} ]] || git_cmd+=(-c "http.extraheader=${header}")
  "${git_cmd[@]}" fetch -q --no-tags --filter=blob:none "${url}" \
    "+refs/heads/${base_branch}:${BASE_REF}" \
    "+refs/pull/${pr}/head:${HEAD_REF}"
  echo "fetched ${HEAD_REF} and ${BASE_REF} for PR #${pr}"
}

main "$@"

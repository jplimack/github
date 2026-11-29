#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SIZE="${HERE}/../../scripts/pr-size.sh"

assert_status "within the target prints nothing" 0 "${SIZE}" body 500 12 500
assert_eq "no comment at exactly the threshold" "" "${OUT}"
assert_status "one line over comments" 0 "${SIZE}" body 501 12 500
assert_contains "names the size" "${OUT}" "**501** lines in **12** files"
assert_contains "says how far over" "${OUT}" "**1** over"
assert_contains "stays advisory" "${OUT}" "does not block"
assert_status "a large PR is reported" 0 "${SIZE}" body 2600 40 500
assert_contains "large overshoot" "${OUT}" "**2100** over"
assert_status "non-numeric lines are rejected" 2 "${SIZE}" body many 1 500
assert_status "missing arguments are a usage error" 2 "${SIZE}" body 1 2
assert_status "unknown subcommand is a usage error" 2 "${SIZE}" nope

# run: fetch a PR from a local remote and count its changed lines
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT
ORIGIN="${TMP}/origin"
git init -q -b main "${ORIGIN}"
(
  cd "${ORIGIN}"
  git config user.name test && git config user.email test@example.com
  git config uploadpack.allowFilter true && git config uploadpack.allowAnySHA1InWant true
  echo base >f && git add f && git commit -q -m base
  git checkout -q -b pr
  seq 1 20 >g && git add g && git commit -q -m "add twenty lines"
  git update-ref refs/pull/1/head HEAD
  git checkout -q main
)
run_size() { PR_NUMBER=1 BASE_REF=main REMOTE_URL="file://${ORIGIN}" GITHUB_REPOSITORY=o/r GITHUB_OUTPUT="${TMP}/out" "$@"; }
output() { grep "^$1=" "${TMP}/out" | tail -1 | cut -d= -f2-; }
: >"${TMP}/out"
THRESHOLD=5 assert_status "run succeeds on a PR over the threshold" 0 run_size "${SIZE}" run
assert_eq "run counts the PR's lines" 20 "$(output lines)"
assert_eq "run reports over" true "$(output over)"
: >"${TMP}/out"
THRESHOLD=50 assert_status "run succeeds on a PR within the threshold" 0 run_size "${SIZE}" run
assert_eq "within the threshold is not over" false "$(output over)"
THRESHOLD=5 EXCLUDE_GLOBS=g assert_status "excluded files are not counted" 0 run_size "${SIZE}" run
assert_eq "excluded count" 0 "$(output lines)"
finish

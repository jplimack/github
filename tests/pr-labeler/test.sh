#!/usr/bin/env bash
# End to end test of scripts/pr-labeler.sh: a local bare repo plays GitHub (refs/pull/<n>/head) and a
# stubbed gh plays the API. Proves the PR is only fetched, the labels are computed, and the budget is 1 read + 1 write.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
readonly LABELER="${HERE}/../../scripts/pr-labeler.sh"

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT

# A "fork" PR: its head only exists as refs/pull/9/head on the remote.
SRC="${TMP}/src"
git init -q -b main "${SRC}"
cd "${SRC}"
echo base >README.txt
git add -A
git commit -q -m base
git checkout -q -b fork-branch
mkdir docs
seq 1 120 >docs/guide.md
seq 1 5 >evil.sh # never executed
git add -A
git commit -q -m "docs: add a guide"
REMOTE="${TMP}/remote.git"
git init -q --bare "${REMOTE}"
git -C "${REMOTE}" config uploadpack.allowFilter true
git push -q "${REMOTE}" main:refs/heads/main fork-branch:refs/pull/9/head

mkdir "${TMP}/bin"
cat >"${TMP}/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"${CALL_LOG}"
if [[ $2 == graphql ]]; then
  printf '%s\n' '{"data":{"repository":{"pullRequest":{"labels":{"nodes":[{"name":"bug"}]}},"labels":{"nodes":[]}}}}'
elif [[ $* == *"-X PUT"* ]]; then
  cat >"${CALL_LOG}.put"
fi
STUB
chmod +x "${TMP}/bin/gh"
export PATH="${TMP}/bin:${PATH}" CALL_LOG="${TMP}/calls"
export REMOTE_URL="file://${REMOTE}" PR_NUMBER=9 BASE_REF=main GITHUB_REPOSITORY=o/r
export GITHUB_OUTPUT="${TMP}/out"
: >"${GITHUB_OUTPUT}"
cd "${TMP}"

assert_status "the labeler succeeds on a fork PR" 0 "${LABELER}"
labels=$(jq -c '.labels | sort' "${CALL_LOG}.put")
assert_eq "labels are written and bug is kept" '["area/docs","area/shell","bug","complexity/low","size/S"]' "${labels}"
assert_eq "one read, two label creations, one write" 6 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"
assert_contains "the call count is an output" "$(cat "${GITHUB_OUTPUT}")" "api-calls=6"
assert_contains "the labels are an output" "$(cat "${GITHUB_OUTPUT}")" "labels=size/S,complexity/low,area/docs,area/shell"

: >"${CALL_LOG}"
: >"${CALL_LOG}.put"
DRY_RUN=true assert_status "dry run succeeds" 0 "${LABELER}"
assert_eq "a dry run makes only the read" 1 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"

assert_status "a missing PR number fails" 1 env -u PR_NUMBER "${LABELER}"
finish

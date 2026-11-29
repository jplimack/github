#!/usr/bin/env bash
# Tests for scripts/diff-stats.sh and scripts/fetch-pr.sh against throwaway git repos.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
readonly STATS="${HERE}/../../scripts/diff-stats.sh"
readonly FETCH="${HERE}/../../scripts/fetch-pr.sh"

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT

# lines <n> prints n distinct lines.
lines() { seq 1 "$1"; }

# commit <message> commits everything in the current repo.
commit() {
  git add -A
  git commit -q -m "$1"
}

REPO="${TMP}/repo"
git init -q -b main "${REPO}"
cd "${REPO}"
lines 10 >keep.txt
lines 5 >old.txt
commit base
BASE=$(git rev-parse HEAD)

git checkout -q -b pr
lines 30 >new.txt # +30
lines 12 >keep.txt # 10 lines kept, 2 added
rm old.txt # -5
lines 400 >package-lock.json
lines 80 >go.sum
mkdir -p sub/dir
lines 7 >sub/dir/yarn.lock
lines 9 >api.pb.go
printf '\0\1\2\0' >blob.bin
commit pr
HEAD_SHA=$(git rev-parse HEAD)

summary=$("${STATS}" --summary "${BASE}" "${HEAD_SHA}")
assert_contains "added lines are counted" "${summary}" "additions=32"
assert_contains "deleted lines are counted" "${summary}" "deletions=5"
assert_contains "lines is additions plus deletions" "${summary}" "lines=37"
assert_contains "excluded files are not counted" "${summary}" "counted-files=4"
assert_contains "every changed file is listed" "${summary}" "files=8"

files=$("${STATS}" "${BASE}" "${HEAD_SHA}")
assert_contains "lockfile is flagged excluded" "${files}" $'400\t0\tpackage-lock.json\t0'
assert_contains "nested lockfile matches by base name" "${files}" $'7\t0\tsub/dir/yarn.lock\t0'
assert_contains "generated file is excluded" "${files}" $'9\t0\tapi.pb.go\t0'
assert_contains "binary file counts as zero lines" "${files}" $'0\t0\tblob.bin\t1'
assert_contains "source file is counted" "${files}" $'30\t0\tnew.txt\t1'

custom=$("${STATS}" --summary --exclude 'sub/*' --exclude 'new.txt' "${BASE}" "${HEAD_SHA}")
assert_contains "custom globs add to the defaults" "${custom}" "lines=7"

raw=$("${STATS}" --summary --no-default-excludes "${BASE}" "${HEAD_SHA}")
assert_contains "no-default-excludes counts lockfiles" "${raw}" "lines=$((37 + 400 + 80 + 7 + 9))"

# A commit that lands on main after the PR branched must not count towards the PR.
git checkout -q main
lines 500 >unrelated.txt
commit "main moves on"
MAIN_SHA=$(git rev-parse HEAD)
moved=$("${STATS}" --summary "${MAIN_SHA}" "${HEAD_SHA}")
assert_contains "three-dot diff ignores later base commits" "${moved}" "lines=37"

empty=$("${STATS}" --summary "${BASE}" "${BASE}")
assert_contains "an empty diff has zero lines" "${empty}" "lines=0"
assert_eq "an empty diff lists no files" "" "$("${STATS}" "${BASE}" "${BASE}")"

assert_status "missing arguments are a usage error" 1 "${STATS}" "${BASE}"
assert_status "unknown flag is a usage error" 1 "${STATS}" --bogus "${BASE}" "${HEAD_SHA}"
assert_status "an unknown revision fails" 1 "${STATS}" --summary nope "${HEAD_SHA}"

# fetch-pr.sh against a local "remote" that mimics GitHub's refs/pull/<n>/head.
REMOTE="${TMP}/remote.git"
git init -q --bare "${REMOTE}"
git -C "${REMOTE}" config uploadpack.allowFilter true
git -C "${REPO}" push -q "${REMOTE}" "main:refs/heads/main" "${HEAD_SHA}:refs/pull/7/head"
CLONE="${TMP}/clone"
mkdir "${CLONE}"
cd "${CLONE}"
REMOTE_URL="file://${REMOTE}" assert_status "fetch-pr fetches the PR and base" 0 "${FETCH}" 7 main
assert_eq "head ref points at the PR head" "${HEAD_SHA}" "$(git rev-parse refs/jp/head)"
assert_eq "base ref points at the base branch" "${MAIN_SHA}" "$(git rev-parse refs/jp/base)"
assert_eq "nothing is checked out" "" "$(ls)"
fetched=$("${STATS}" --summary refs/jp/base refs/jp/head)
assert_contains "stats work on the fetched refs" "${fetched}" "lines=37"
assert_status "non-numeric PR number is rejected" 1 "${FETCH}" "7;rm" main

finish

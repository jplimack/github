#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly CACHE="${HERE}/../../scripts/tool-cache.sh"

assert_status "key follows the scheme" 0 "${CACHE}" key typos Linux X64 v1.2.3 abc123
assert_eq "key value" "jp-typos-linux-x64-v1.2.3-abc123" "${OUT}"
assert_status "empty hash becomes nohash" 0 "${CACHE}" key typos Linux ARM64 1.0
assert_eq "nohash key" "jp-typos-linux-arm64-1.0-nohash" "${OUT}"
assert_status "a slash in a key part is rejected" 1 "${CACHE}" key "a/b" Linux X64 1
assert_status "wrong argument count is rejected" 2 "${CACHE}" key typos Linux

assert_status "push to default saves" 0 "${CACHE}" can-save push refs/heads/main main
assert_eq "push to default" "true" "${OUT}"
assert_status "push to a branch" 0 "${CACHE}" can-save push refs/heads/feat main
assert_eq "push to other branch does not save" "false" "${OUT}"
assert_status "pull request" 0 "${CACHE}" can-save pull_request refs/pull/1/merge main
assert_eq "pull request does not save" "false" "${OUT}"
assert_status "scheduled run on default saves" 0 "${CACHE}" can-save schedule refs/heads/main main
assert_eq "schedule saves" "true" "${OUT}"

assert_status "branch push may use the cache" 0 "${CACHE}" refuse-release push refs/heads/main
assert_status "release event is refused" 1 "${CACHE}" refuse-release release refs/tags/v1.0.0
assert_status "tag push is refused" 1 "${CACHE}" refuse-release push refs/tags/v1.0.0
assert_contains "refusal explains why" "${OUT}" "release or tag"
finish

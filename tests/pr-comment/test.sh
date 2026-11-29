#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly RENDER="${HERE}/../../.github/actions/pr-comment/render.sh"

assert_status "a valid key renders" 0 "${RENDER}" "commits" "hello"
assert_eq "marker comes first, then the body" $'<!-- jp:commits -->\nhello' "${OUT}"
assert_status "multi-line bodies are kept" 0 "${RENDER}" "k1" $'line one\nline two'
assert_contains "second line survives" "${OUT}" "line two"
assert_status "uppercase key is rejected" 1 "${RENDER}" "Commits" "x"
assert_status "key that could close the comment marker is rejected" 1 "${RENDER}" "a-->b" "x"
assert_status "empty key is rejected" 1 "${RENDER}" "" "x"
assert_status "missing body is rejected" 1 "${RENDER}" "commits"
finish

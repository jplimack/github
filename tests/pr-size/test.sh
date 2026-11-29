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
finish

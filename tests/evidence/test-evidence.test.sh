#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly EVIDENCE="${HERE}/../../scripts/collect-test-evidence.sh"

field() { jq -c "$1" <<<"${OUT}"; }

assert_status "a full predicate" 0 "${EVIDENCE}" --repo o/r --sha abc --stage lint=success --stage test=success --stage fuzz=skipped --coverage 87.5 --fuzz-time 30s --tool go=1.27.4 --run-url https://x/run/1
assert_eq "schema version" 1 "$(field .schemaVersion)"
assert_eq "commit" '"abc"' "$(field .commit)"
assert_eq "stages" '{"lint":"success","test":"success","fuzz":"skipped"}' "$(field .stages)"
assert_eq "skipped stages do not break allPassed" true "$(field .allPassed)"
assert_eq "coverage is a number" 87.5 "$(field .coverage)"
assert_eq "fuzz time" '"30s"' "$(field .fuzzTime)"
assert_eq "tools" '{"go":"1.27.4"}' "$(field .tools)"
assert_status "a failed stage" 0 "${EVIDENCE}" --repo o/r --sha abc --stage lint=success --stage test=failure
assert_eq "one failure means not allPassed" false "$(field .allPassed)"
assert_status "no optional data" 0 "${EVIDENCE}" --repo o/r --sha abc
assert_eq "no stages is vacuously passed" true "$(field .allPassed)"
assert_eq "missing coverage is null" null "$(field .coverage)"
assert_status "a non-numeric coverage is rejected" 2 "${EVIDENCE}" --repo o/r --sha abc --coverage lots
assert_status "a malformed stage is rejected" 2 "${EVIDENCE}" --repo o/r --sha abc --stage nope
assert_status "repo and sha are required" 2 "${EVIDENCE}" --repo o/r
assert_status "the type URI is printed" 0 "${EVIDENCE}" --print-type
assert_contains "type URI" "${OUT}" "/predicates/test-evidence/v1"
finish

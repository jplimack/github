#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly GATE="${HERE}/../../scripts/ci-gate.sh"

gate() { CI_GATE_DETECTOR=changes "${GATE}" <<<"$1"; }
plain() { "${GATE}" <<<"$1"; }

assert_status "all success passes" 0 gate '{"changes":{"result":"success"},"lint":{"result":"success"}}'
assert_status "a skipped job passes" 0 gate '{"changes":{"result":"success"},"lint":{"result":"success"},"t":{"result":"skipped"}}'
assert_status "a failed job fails" 1 gate '{"changes":{"result":"success"},"lint":{"result":"failure"}}'
assert_contains "names the failed job" "${OUT}" "lint=failure"
assert_status "a cancelled job fails" 1 gate '{"changes":{"result":"success"},"lint":{"result":"cancelled"}}'
assert_status "failed change detection fails even if everything else was skipped" 1 gate '{"changes":{"result":"failure"},"t":{"result":"skipped"}}'
assert_contains "explains why" "${OUT}" "skipped jobs cannot be trusted"
assert_status "skipped change detection fails" 1 gate '{"changes":{"result":"skipped"},"t":{"result":"skipped"}}'
assert_status "missing change detection fails" 1 gate '{"lint":{"result":"success"}}'
assert_status 'without a detector a lone job passes' 0 plain '{"lint":{"result":"success"}}'
assert_status 'without a detector a failure still fails' 1 plain '{"lint":{"result":"failure"},"t":{"result":"skipped"}}'
assert_status 'without a detector skipped jobs pass' 0 plain '{"a":{"result":"skipped"},"b":{"result":"success"}}'
assert_status 'a cancelled job fails without a detector too' 1 plain '{"a":{"result":"cancelled"}}'
assert_status 'needs that is not an object is rejected' 1 plain '"nope"'
assert_status 'garbage is rejected' 1 plain 'not json'
finish

#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly GATE="${HERE}/../../scripts/ci-gate.sh"

gate() { "${GATE}" <<<"$1"; }

assert_status "all success passes" 0 gate '{"changes":{"result":"success"},"lint":{"result":"success"}}'
assert_status "a skipped job passes" 0 gate '{"changes":{"result":"success"},"lint":{"result":"success"},"t":{"result":"skipped"}}'
assert_status "a failed job fails" 1 gate '{"changes":{"result":"success"},"lint":{"result":"failure"}}'
assert_contains "names the failed job" "${OUT}" "lint=failure"
assert_status "a cancelled job fails" 1 gate '{"changes":{"result":"success"},"lint":{"result":"cancelled"}}'
assert_status "failed change detection fails even if everything else was skipped" 1 gate '{"changes":{"result":"failure"},"t":{"result":"skipped"}}'
assert_contains "explains why" "${OUT}" "skipped jobs cannot be trusted"
assert_status "skipped change detection fails" 1 gate '{"changes":{"result":"skipped"},"t":{"result":"skipped"}}'
assert_status "missing change detection fails" 1 gate '{"lint":{"result":"success"}}'
finish

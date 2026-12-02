#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WORKFLOW="${HERE}/../../.github/workflows/oci-publish.yaml"

assert_setup_step "${WORKFLOW}" 'actions/setup-go@' '- uses: docker/login-action@'
assert_contains "go is installed only when go-version-file is set" "$(grep -A1 -F 'actions/setup-go@' "${WORKFLOW}")" "if: inputs.go-version-file != ''"
assert_contains "go is installed without a cache" "$(grep -A4 -F 'actions/setup-go@' "${WORKFLOW}")" 'cache: false'
assert_status "go is installed after the signing guard" 0 step_order "${WORKFLOW}" 'attest-guard.sh' 'actions/setup-go@'
finish

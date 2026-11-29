#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
resolve="${HERE}/../../.github/actions/resolve-go-version/resolve.sh"
fx="${HERE}/fixtures"

assert_status "toolchain line wins over go line" 0 "$resolve" "$fx/toolchain/go.mod"
assert_eq "toolchain version" "1.27.4" "$OUT"
assert_status "go line used when there is no toolchain line" 0 "$resolve" "$fx/go-only/go.mod"
assert_eq "go-only version" "1.26.2" "$OUT"
assert_status "toolchain default is ignored" 0 "$resolve" "$fx/default-toolchain/go.mod"
assert_eq "default toolchain falls back to go line" "1.26.2" "$OUT"
assert_status "go.mod without a version fails" 1 "$resolve" "$fx/empty/go.mod"
assert_contains "empty failure names the file" "$OUT" "no go or toolchain line"
assert_status "missing go.mod fails" 1 "$resolve" "$fx/nope/go.mod"
assert_contains "missing failure says not found" "$OUT" "not found"
finish

#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
script="${HERE}/../../scripts/check-pr-title.sh"

assert_status "feat is accepted" 0 "$script" "feat: add go-ci"
assert_status "scope and breaking marker are accepted" 0 "$script" "fix(go-ci)!: rename input"
assert_status "missing type is rejected" 1 "$script" "add go-ci"
assert_status "unknown type is rejected" 1 "$script" "feature: add go-ci"
assert_status "empty description is rejected" 1 "$script" "feat: "
assert_status "missing title argument is rejected" 1 "$script"
finish

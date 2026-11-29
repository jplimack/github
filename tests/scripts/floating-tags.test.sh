#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
float="${HERE}/../../scripts/floating-tags.sh"
verify="${HERE}/../../scripts/verify-tags.sh"

work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT
git init -q --bare "${work}/remote.git"
git init -q -b main "${work}/repo"
cd "${work}/repo"
git config user.name test && git config user.email test@example.com
git remote add origin "${work}/remote.git"
commit_of() { git rev-parse "$1^{commit}"; }
commit() { git commit -q --allow-empty -m "$1"; }
commit one && git tag v1.0.0
commit two && git tag v1.0.1
commit three && git tag v1.1.0
commit four && git tag v2.0.0

assert_status "verify fails before floating tags exist" 1 "$verify" v1.0.0
assert_status "first release creates v1 and v1.0" 0 "$float" v1.0.0
assert_status "three tags agree after first release" 0 "$verify" v1.0.0
assert_status "patch release moves v1 and v1.0 forward" 0 "$float" v1.0.1
assert_eq "v1.0 is v1.0.1" "$(commit_of v1.0.1)" "$(commit_of v1.0)"
assert_status "minor release moves v1 but not v1.0" 0 "$float" v1.1.0
assert_eq "v1 is v1.1.0" "$(commit_of v1.1.0)" "$(commit_of v1)"
assert_eq "v1.0 stays at v1.0.1" "$(commit_of v1.0.1)" "$(commit_of v1.0)"
assert_eq "remote v1 matches" "$(commit_of v1.1.0)" "$(git --git-dir="${work}/remote.git" rev-parse "v1^{commit}")"
assert_status "re-running the same release is idempotent" 0 "$float" v1.1.0
assert_status "moving v1 backwards is refused" 1 "$float" v1.0.0
assert_contains "refusal says why" "$OUT" "refusing to move"
assert_status "a new major gets its own v2" 0 "$float" v2.0.0
assert_eq "v1 untouched by v2" "$(commit_of v1.1.0)" "$(commit_of v1)"
assert_status "malformed version is rejected" 1 "$float" 1.2.3
assert_status "missing tag is rejected" 1 "$float" v9.9.9
finish

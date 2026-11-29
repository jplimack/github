#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly TAGS="${HERE}/../../scripts/oci-tags.sh"

tags() { "${TAGS}" "$@" 2>&1 | tr '\n' ' '; }

assert_eq "a release gets the full, minor and major tags" "1.2.3 1.2 1 " "$(tags 1.2.3)"
assert_eq "--latest adds latest to a release" "1.2.3 1.2 1 latest " "$(tags 1.2.3 --latest)"
assert_eq "a leading v is dropped" "2.0.0 2.0 2 " "$(tags v2.0.0)"
assert_eq "a pre-release gets only its full tag" "1.2.3-rc.1 " "$(tags 1.2.3-rc.1)"
assert_eq "a pre-release never gets latest" "1.2.3-rc.1 " "$(tags 1.2.3-rc.1 --latest)"
assert_eq "build metadata is made tag-safe" "1.2.3_abc 1.2 1 " "$(tags 1.2.3+abc)"
assert_eq "a zero version" "0.0.1 0.0 0 " "$(tags 0.0.1)"
assert_eq "a ci pre-release" "0.0.0-ci.42 " "$(tags 0.0.0-ci.42)"
assert_status "a non-semver version is rejected" 1 "${TAGS}" 1.2
assert_status "a branch name is rejected" 1 "${TAGS}" main
assert_status "no version is a usage error" 2 "${TAGS}"
assert_status "an unknown flag is a usage error" 2 "${TAGS}" 1.2.3 --nope
assert_status "two versions are a usage error" 2 "${TAGS}" 1.2.3 1.2.4
finish

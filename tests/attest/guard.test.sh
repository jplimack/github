#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly GUARD="${HERE}/../../scripts/attest-guard.sh"

guard() { env DEFAULT_BRANCH=main REPOSITORY=o/r "$@" "${GUARD}"; }

assert_status "push to the default branch may sign" 0 guard EVENT=push REF=refs/heads/main
assert_status "a tag push may sign" 0 guard EVENT=push REF=refs/tags/v1.2.3
assert_status "a release may sign" 0 guard EVENT=release REF=refs/tags/v1.2.3
assert_status "a manual run on the default branch may sign" 0 guard EVENT=workflow_dispatch REF=refs/heads/main
assert_status "a push to another branch may not" 1 guard EVENT=push REF=refs/heads/feature
assert_contains "says why" "${OUT}" "only allowed on main or a tag"
assert_status "a manual run on a feature branch may not" 1 guard EVENT=workflow_dispatch REF=refs/heads/feature
assert_status "a pull request may not sign in production mode" 1 guard EVENT=pull_request REF=refs/pull/1/merge HEAD_REPOSITORY=o/r
assert_status "a same-repo pull request may sign in test mode" 0 guard EVENT=pull_request REF=refs/pull/1/merge HEAD_REPOSITORY=o/r MODE=test
assert_status "a fork pull request never signs, even in test mode" 1 guard EVENT=pull_request REF=refs/pull/1/merge HEAD_REPOSITORY=x/r MODE=test
assert_contains "fork refusal is explicit" "${OUT}" "fork pull requests never sign"
assert_status "pull_request_target never signs" 1 guard EVENT=pull_request_target REF=refs/heads/main HEAD_REPOSITORY=o/r MODE=test
assert_status "an unknown mode is rejected" 1 guard EVENT=push REF=refs/heads/main MODE=yolo
assert_status "missing environment is an error" 1 env -u EVENT "${GUARD}"
finish

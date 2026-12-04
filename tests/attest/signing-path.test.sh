#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PATH_SCRIPT="${HERE}/../../scripts/signing-path.sh"

choose() { env -u VISIBILITY -u BACKENDS -u SIGNING_PATH "$@" "${PATH_SCRIPT}"; }

assert_status "a public repository keeps the GitHub path" 0 choose VISIBILITY=public
assert_contains "github-attestation" "${OUT}" "path=github-attestation"
assert_contains "backends unchanged" "${OUT}" "backends=github,cosign"
assert_status "an internal repository keeps the GitHub path" 0 choose VISIBILITY=internal BACKENDS=github
assert_contains "its backends are kept" "${OUT}" "backends=github"
assert_status "a private repository signs keyless" 0 choose VISIBILITY=private
assert_contains "keyless path" "${OUT}" "path=sigstore-keyless-public-rekor"
assert_contains "cosign only" "${OUT}" "backends=cosign"
assert_contains "says why" "${OUT}" "GitHub stores attestations for private repositories only on paid plans"
assert_status "a private repository asking for github only still signs, with cosign" 0 choose VISIBILITY=private BACKENDS=github
assert_contains "cosign replaces github" "${OUT}" "backends=cosign"
assert_status "an explicit github path on a private repository is honoured" 0 choose VISIBILITY=private SIGNING_PATH=github-attestation
assert_contains "github path" "${OUT}" "path=github-attestation"
assert_status "an explicit keyless path on a public repository is honoured" 0 choose VISIBILITY=public SIGNING_PATH=sigstore-keyless-public-rekor
assert_contains "keyless" "${OUT}" "path=sigstore-keyless-public-rekor"
assert_status "an unknown visibility fails closed" 1 choose
assert_contains "explains" "${OUT}" "visibility is unknown"
assert_status "an unknown path is refused" 1 choose VISIBILITY=public SIGNING_PATH=maybe
finish

#!/usr/bin/env bash
# The keyless path must never upload predicate content to the public Rekor log: no `cosign attest*` on that path.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly ACTION="${HERE}/../../.github/actions/attest/action.yml"

keyless=$(step_block "${ACTION}" "Sign the artifact and its evidence with cosign keyless, only hashes to the public Rekor log")
assert_contains "the keyless step runs only on the keyless path" "${keyless}" "if: steps.path.outputs.path == 'sigstore-keyless-public-rekor'"
assert_contains "it signs through cosign-sign.sh" "${keyless}" 'scripts/cosign-sign.sh'
if grep -qE 'cosign-attest|cosign attest|attest-blob' <<<"$(grep -v '^#' <<<"${keyless}")"; then bad "it never attests"; else ok "it never attests"; fi
evidence=$(step_block "${ACTION}" "Sign the evidence with cosign (public Sigstore)")
assert_contains "cosign attest is skipped on the keyless path" "${evidence}" "steps.path.outputs.path != 'sigstore-keyless-public-rekor'"
sign=$(cat "${HERE}/../../scripts/cosign-sign.sh")
if grep -qE '"\$\{cosign\}" attest' <<<"${sign}"; then bad "cosign-sign.sh never calls attest"; else ok "cosign-sign.sh never calls attest"; fi
finish

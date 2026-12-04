#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly COSIGN="${HERE}/../../scripts/cosign-attest.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

printf '#!/usr/bin/env bash\necho "$*" >>"%s/calls"\n' "${TMP}" >"${TMP}/cosign"
chmod +x "${TMP}/cosign"
export COSIGN_BIN="${TMP}/cosign"
echo '{}' >"${TMP}/p.json"
echo data >"${TMP}/a.tgz"
readonly TYPE=https://example.test/p/v1
readonly DIGEST=sha256:0000000000000000000000000000000000000000000000000000000000000000

assert_status "a blob is attested with a bundle" 0 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --blob "${TMP}/a.tgz"
assert_contains "uses attest-blob keyless" "$(cat "${TMP}/calls")" "attest-blob --yes --predicate ${TMP}/p.json --type ${TYPE} --bundle ${TMP}/a.tgz.p.sigstore.json ${TMP}/a.tgz"
assert_status "an explicit bundle path is used" 0 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --blob "${TMP}/a.tgz" --bundle "${TMP}/out.json"
assert_contains "bundle path" "$(tail -1 "${TMP}/calls")" "--bundle ${TMP}/out.json"
assert_status "an image is attested by digest" 0 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --image "ghcr.io/o/i@${DIGEST}"
assert_contains "uses attest for images" "$(tail -1 "${TMP}/calls")" "attest --yes --predicate ${TMP}/p.json --type ${TYPE} ghcr.io/o/i@${DIGEST}"
assert_status "an image bundle can be kept" 0 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --image "ghcr.io/o/i@${DIGEST}" --bundle "${TMP}/image.p.sigstore.json"
assert_contains "bundle passed for the image" "$(tail -1 "${TMP}/calls")" "attest --yes --predicate ${TMP}/p.json --type ${TYPE} --bundle ${TMP}/image.p.sigstore.json ghcr.io/o/i@${DIGEST}"
assert_status "a tag is refused" 1 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --image ghcr.io/o/i:latest
assert_contains "explains" "${OUT}" "pinned by digest"
assert_status "blob and image together are refused" 2 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --blob "${TMP}/a.tgz" --image "ghcr.io/o/i@${DIGEST}"
assert_status "a missing predicate file fails" 1 "${COSIGN}" --predicate "${TMP}/none.json" --type "${TYPE}" --blob "${TMP}/a.tgz"
assert_status "a missing artifact fails" 1 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}" --blob "${TMP}/none"
assert_status "no subject is a usage error" 2 "${COSIGN}" --predicate "${TMP}/p.json" --type "${TYPE}"
finish

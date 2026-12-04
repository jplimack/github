#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SIGN="${HERE}/../../scripts/cosign-sign.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake cosign: records its arguments and writes a bundle with Rekor log index 4242 to --bundle, unless NO_TLOG.
cat >"${TMP}/cosign" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${FAKE_DIR}/calls"
for ((i = 1; i <= $#; i++)); do
  if [[ ${!i} == --bundle ]]; then j=$((i + 1)); bundle=${!j}; fi
done
if [[ -n ${NO_TLOG:-} ]]; then echo '{"verificationMaterial":{}}' >"${bundle}"; else
  echo '{"verificationMaterial":{"tlogEntries":[{"logIndex":"4242"}]}}' >"${bundle}"; fi
FAKE
chmod +x "${TMP}/cosign"
export FAKE_DIR=${TMP} COSIGN_BIN="${TMP}/cosign"
echo data >"${TMP}/a.tgz"
readonly DIGEST=sha256:0000000000000000000000000000000000000000000000000000000000000000

assert_status "a file is signed with a bundle beside it" 0 "${SIGN}" --blob "${TMP}/a.tgz"
assert_eq "prints the subject and its Rekor log index" "${TMP}/a.tgz 4242" "$(tail -1 <<<"${OUT}")"
assert_contains "uses sign-blob keyless" "$(tail -1 "${TMP}/calls")" "sign-blob --yes --bundle ${TMP}/a.tgz.sigstore.json ${TMP}/a.tgz"
assert_status "an image is signed by digest" 0 "${SIGN}" --image "ghcr.io/o/i@${DIGEST}" --bundle "${TMP}/image.sigstore.json"
assert_contains "uses sign" "$(tail -1 "${TMP}/calls")" "sign --yes --bundle ${TMP}/image.sigstore.json ghcr.io/o/i@${DIGEST}"
assert_contains "and reports its index" "${OUT}" "ghcr.io/o/i@${DIGEST} 4242"
assert_status "an image tag is refused" 1 "${SIGN}" --image ghcr.io/o/i:latest --bundle "${TMP}/x.json"
assert_contains "explains" "${OUT}" "pinned by digest"
assert_status "an image without a bundle path is a usage error" 2 "${SIGN}" --image "ghcr.io/o/i@${DIGEST}"
assert_status "a missing file fails" 1 "${SIGN}" --blob "${TMP}/none"
assert_status "both subjects are refused" 2 "${SIGN}" --blob "${TMP}/a.tgz" --image "ghcr.io/o/i@${DIGEST}"
assert_status "a bundle with no Rekor entry fails" 1 env NO_TLOG=1 "${SIGN}" --blob "${TMP}/a.tgz"
assert_contains "says so" "${OUT}" "no Rekor entry"
finish

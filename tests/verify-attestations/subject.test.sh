#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly RESOLVE="${HERE}/../../scripts/resolve-subject.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT
readonly DIGEST=sha256:0000000000000000000000000000000000000000000000000000000000000000

echo hello >"${TMP}/artifact.tgz"
assert_status "an existing file is passed through" 0 "${RESOLVE}" "${TMP}/artifact.tgz" "${TMP}/dl"
assert_eq "the path is printed" "${TMP}/artifact.tgz" "${OUT}"
assert_status "a missing file is an error" 1 "${RESOLVE}" "${TMP}/none.tgz" "${TMP}/dl"
assert_status "an OCI reference pinned by digest is passed through" 0 "${RESOLVE}" "oci://ghcr.io/o/i@${DIGEST}" "${TMP}/dl"
assert_eq "the reference is printed" "oci://ghcr.io/o/i@${DIGEST}" "${OUT}"
assert_status "an OCI tag is refused" 1 "${RESOLVE}" oci://ghcr.io/o/i:latest "${TMP}/dl"
assert_contains "says to pin by digest" "${OUT}" "pinned by digest"
assert_status "plain http is refused" 1 "${RESOLVE}" http://example.test/a.tgz "${TMP}/dl"
# A fake curl that writes its --output file, so the https branch is tested without a network.
mkdir -p "${TMP}/bin"
cat >"${TMP}/bin/curl" <<'FAKE'
#!/usr/bin/env bash
while [[ $# -gt 0 ]]; do
  if [[ $1 == --output ]]; then out=$2; fi
  last=$1
  shift
done
printf 'downloaded from %s\n' "${last}" >"${out}"
FAKE
chmod +x "${TMP}/bin/curl"
PATH="${TMP}/bin:${PATH}" assert_status "an https file is downloaded" 0 "${RESOLVE}" "https://example.test/rel/gh_1.tar.gz?token=x" "${TMP}/dl"
assert_contains "the local path is printed last" "${OUT}" "${TMP}/dl/gh_1.tar.gz"
assert_eq "the file was written" "downloaded from https://example.test/rel/gh_1.tar.gz?token=x" "$(cat "${TMP}/dl/gh_1.tar.gz")"
assert_contains "its sha256 is reported" "${OUT}" "sha256 "
finish

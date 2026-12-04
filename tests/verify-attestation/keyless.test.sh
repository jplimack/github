#!/usr/bin/env bash
# The sigstore-keyless-public-rekor path: cosign verifies, the certificate's Build Signer Digest is checked, and
# each signed statement file goes through the same policy as the GitHub path.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly VERIFY="${HERE}/../../scripts/verify-attestation.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

readonly PROV=https://slsa.dev/provenance/v1
readonly VULN=https://in-toto.io/attestation/vulns/v0.1
readonly REVIEW=https://jplimack.github.io/github/predicates/review-evidence/v1
readonly SHA=1111111111111111111111111111111111111111
readonly OTHER_SHA=2222222222222222222222222222222222222222
readonly DIGEST=sha256:0000000000000000000000000000000000000000000000000000000000000000

# A fake cosign: records its arguments; fails when its subcommand is listed in FAIL (space-separated).
cat >"${TMP}/cosign" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${FAKE_DIR}/calls"
[[ " ${FAIL:-} " != *" $1 "* ]]
FAKE
chmod +x "${TMP}/cosign"
export FAKE_DIR=${TMP} COSIGN_BIN="${TMP}/cosign" FAIL=''

# cert <sha>: base64 DER of a self-signed certificate whose Build Signer Digest extension is <sha>.
cert() {
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout "${TMP}/key.pem" -subj /CN=t -days 1 \
    -addext "1.3.6.1.4.1.57264.1.10=ASN1:UTF8String:$1" -outform DER 2>/dev/null | base64 | tr -d '\n'
}
CERT_OK=$(cert "${SHA}")
CERT_OTHER=$(cert "${OTHER_SHA}")
readonly CERT_OK CERT_OTHER
signature_bundle() { # <file> <cert>
  printf '{"verificationMaterial":{"certificate":{"rawBytes":"%s"},"tlogEntries":[{"logIndex":"7"}]},"messageSignature":{}}' "$2" >"$1"
}
sha() { if command -v sha256sum >/dev/null; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
evidence() { # <statement file> <cert> <type> <predicate json> <subject sha256>: a signed statement and its bundle
  printf '{"_type":"https://in-toto.io/Statement/v1","subject":[{"name":"x","digest":{"sha256":"%s"}}],"predicateType":"%s","predicate":%s}' \
    "$5" "$3" "$4" >"$1"
  signature_bundle "$1.sigstore.json" "$2"
}

readonly ART="${TMP}/dist/app.tgz"
mkdir -p "${TMP}/dist" "${TMP}/img"
echo data >"${ART}"
base=(--subject "${ART}" --repo o/r --signer-workflow tx0tx/github/.github/workflows/go-release.yaml --signing-path sigstore-keyless-public-rekor)
reset() { rm -f "${TMP}"/dist/*.sigstore.json "${TMP}"/dist/*.intoto.json "${TMP}"/img/* "${TMP}/calls"; FAIL=''; }

reset
signature_bundle "${ART}.sigstore.json" "${CERT_OK}"
ART_SHA=$(sha "${ART}")
evidence "${ART}.vuln.intoto.json" "${CERT_OK}" "${VULN}" '{"scanner":{"result":[]}}' "${ART_SHA}"
evidence "${ART}.review.intoto.json" "${CERT_OK}" "${REVIEW}" '{"approvals":[{"login":"a"}]}' "${ART_SHA}"
assert_status "a keyless file verifies with its signature and evidence" 0 "${VERIFY}" "${base[@]}" --signer-digest "${SHA}" \
  --predicate-type "${PROV}" --predicate-type "${VULN}" --predicate-type "${REVIEW}"
assert_contains "the signature row" "${OUT}" "| signature | verified (sigstore keyless, public Rekor) | ok |"
assert_contains "provenance is said to be absent, not faked" "${OUT}" "not produced on the keyless path"
assert_contains "the vuln predicate passed policy" "${OUT}" "| \`${VULN}\` | verified | ok |"
calls=$(cat "${TMP}/calls")
assert_contains "the signature is verified with its bundle" "${calls}" "verify-blob --bundle ${ART}.sigstore.json"
assert_contains "pinned to the signer workflow path" "${calls}" '--certificate-identity-regexp ^https://github\.com/tx0tx/github/\.github/workflows/go-release\.yaml@'
assert_contains "pinned to the GitHub OIDC issuer" "${calls}" "--certificate-oidc-issuer https://token.actions.githubusercontent.com"
assert_contains "pinned to the repository" "${calls}" "--certificate-github-workflow-repository o/r"
assert_contains "each statement's signature is verified" "${calls}" "verify-blob --bundle ${ART}.vuln.intoto.json.sigstore.json"
if grep -q attest <<<"${calls}"; then bad "no attestation verification is needed"; else ok "no attestation verification is needed"; fi

assert_status "a signer digest that differs fails the signature" 1 "${VERIFY}" "${base[@]}" --signer-digest "${OTHER_SHA}"
assert_contains "and says why" "${OUT}" "signer digest is not ${OTHER_SHA}"

FAIL=verify-blob
assert_status "a signature cosign rejects fails" 1 "${VERIFY}" "${base[@]}" --signer-digest "${SHA}"
assert_contains "reported" "${OUT}" "| signature | not verified | - |"
FAIL=''
signature_bundle "${ART}.vuln.intoto.json.sigstore.json" "${CERT_OTHER}"
assert_status "a statement signed by another commit fails" 1 "${VERIFY}" "${base[@]}" --signer-digest "${SHA}" --predicate-type "${VULN}"
assert_contains "named" "${OUT}" "| \`${VULN}\` | not verified | - |"
FAIL=''

evidence "${ART}.vuln.intoto.json" "${CERT_OK}" "${VULN}" '{"scanner":{"result":[]}}' 0000
assert_status "a statement about another artifact fails" 1 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}"
evidence "${ART}.vuln.intoto.json" "${CERT_OK}" "${VULN}" '{"scanner":{"result":[{"id":"CVE-1","severity":[{"score":"CRITICAL"}]}]}}' "${ART_SHA}"
assert_status "the vulnerability policy still applies" 1 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}"
assert_contains "names the severity" "${OUT}" "failed: vulnerability findings at CRITICAL"
assert_status "a predicate with no bundle fails" 1 "${VERIFY}" "${base[@]}" --predicate-type https://example.test/none/v1

reset
assert_status "a file with no signature bundle fails" 1 "${VERIFY}" "${base[@]}"

reset
img=(--subject "oci://ghcr.io/o/i@${DIGEST}" --repo o/r --signer-workflow tx0tx/github/.github/workflows/oci-publish.yaml --signing-path sigstore-keyless-public-rekor)
signature_bundle "${TMP}/img/image.sigstore.json" "${CERT_OK}"
evidence "${TMP}/img/image.vuln.intoto.json" "${CERT_OK}" "${VULN}" '{"scanner":{"result":[]}}' "${DIGEST#sha256:}"
assert_status "a keyless image verifies against the registry and its bundles" 0 "${VERIFY}" "${img[@]}" --bundle-dir "${TMP}/img" \
  --signer-digest "${SHA}" --predicate-type "${VULN}"
calls=$(cat "${TMP}/calls")
assert_contains "the registry signature is checked" "${calls}" "verify --certificate-identity-regexp"
assert_contains "by digest" "${calls}" "ghcr.io/o/i@${DIGEST}"
assert_contains "the image statement's signature is verified" "${calls}" "verify-blob --bundle ${TMP}/img/image.vuln.intoto.json.sigstore.json"
assert_status "an image needs the bundle directory" 2 "${VERIFY}" "${img[@]}"
assert_status "an unknown signing path is a usage error" 2 "${VERIFY}" --subject "${ART}" --repo o/r --signer-workflow w --signing-path other
finish

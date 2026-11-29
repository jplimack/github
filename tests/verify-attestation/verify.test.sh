#!/usr/bin/env bash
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
readonly INPUTS=https://jplimack.github.io/github/predicates/build-inputs/v1

# A fake gh: `attestation verify ... --predicate-type T` prints $TMP/<T with non-alphanumerics as _>.json, or fails.
cat >"${TMP}/gh" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${FAKE_DIR}/calls"
type=''
for ((i = 1; i <= $#; i++)); do
  if [[ ${!i} == --predicate-type ]]; then j=$((i + 1)); type=${!j}; fi
done
f="${FAKE_DIR}/$(printf '%s' "${type}" | tr -c 'a-zA-Z0-9' _).json"
[[ -f ${f} ]] || exit 1
cat "${f}"
FAKE
chmod +x "${TMP}/gh"
export FAKE_DIR=${TMP} GH_BIN="${TMP}/gh"
file_for() { printf '%s/%s.json' "${TMP}" "$(printf '%s' "$1" | tr -c 'a-zA-Z0-9' _)"; }
statement() { # <predicate json>  one verification result
  printf '[{"verificationResult":{"statement":{"predicate":%s}}}]' "$1"
}
base=(--subject artifact.tgz --repo o/r --signer-workflow o/r/.github/workflows/build.yaml)
reset() { rm -f "${TMP}"/*.json "${TMP}/calls"; }

reset
statement '{}' >"$(file_for "${PROV}")"
assert_status "provenance alone verifies by default" 0 "${VERIFY}" "${base[@]}"
assert_contains "the table says verified" "${OUT}" "verified | ok"
assert_contains "pinned to the signer workflow" "$(cat "${TMP}/calls")" "--signer-workflow o/r/.github/workflows/build.yaml"
assert_status "a signer digest is passed through" 0 "${VERIFY}" "${base[@]}" --signer-digest deadbeef
assert_contains "pinned to the signer commit" "$(tail -1 "${TMP}/calls")" "--signer-digest deadbeef"

reset
assert_status "a missing attestation fails" 1 "${VERIFY}" "${base[@]}"
assert_contains "reported as not verified" "${OUT}" "not verified"

reset
statement '{}' >"$(file_for "${PROV}")"
assert_status "a required predicate that is missing fails" 1 "${VERIFY}" "${base[@]}" --predicate-type "${PROV}" --predicate-type "${VULN}"
assert_contains "names the missing one" "${OUT}" "${VULN}"

reset
statement '{"scanner":{"result":[{"id":"CVE-1","severity":[{"method":"x","score":"MEDIUM"}]},{"id":"CVE-2","severity":[{"method":"x","score":"LOW"}]}]}}' >"$(file_for "${VULN}")"
assert_status "findings below the threshold pass" 0 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}"
assert_status "findings at the threshold fail" 1 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}" --fail-on-severity MEDIUM
assert_contains "names the severity" "${OUT}" "MEDIUM"
assert_status "a threshold of NONE disables the policy" 0 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}" --fail-on-severity NONE
statement '{"scanner":{"result":[{"id":"CVE-3","severity":[{"method":"x","score":"critical"}]}]}}' >"$(file_for "${VULN}")"
assert_status "critical fails by default, whatever the case" 1 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}"
statement '{"scanner":{"result":[]}}' >"$(file_for "${VULN}")"
assert_status "no findings passes" 0 "${VERIFY}" "${base[@]}" --predicate-type "${VULN}" --fail-on-severity LOW

reset
statement '{"approvals":[{"login":"a"},{"login":"b"}]}' >"$(file_for "${REVIEW}")"
assert_status "enough approvals" 0 "${VERIFY}" "${base[@]}" --predicate-type "${REVIEW}" --min-approvals 2
assert_status "too few approvals" 1 "${VERIFY}" "${base[@]}" --predicate-type "${REVIEW}" --min-approvals 3
assert_contains "says how many" "${OUT}" "2 approval(s), at least 3 required"
assert_status "no approval requirement by default" 0 "${VERIFY}" "${base[@]}" --predicate-type "${REVIEW}"

reset
statement '{"unpinned":[{"uses":"x/y@v1"}]}' >"$(file_for "${INPUTS}")"
assert_status "unpinned inputs are tolerated by default" 0 "${VERIFY}" "${base[@]}" --predicate-type "${INPUTS}"
assert_status "unpinned inputs fail when required" 1 "${VERIFY}" "${base[@]}" --predicate-type "${INPUTS}" --require-pinned-inputs
statement '{"unpinned":[]}' >"$(file_for "${INPUTS}")"
assert_status "pinned inputs pass" 0 "${VERIFY}" "${base[@]}" --predicate-type "${INPUTS}" --require-pinned-inputs

assert_status "an unknown severity is rejected" 2 "${VERIFY}" "${base[@]}" --fail-on-severity SEVERE
assert_status "a non-numeric approval count is rejected" 2 "${VERIFY}" "${base[@]}" --min-approvals many
assert_status "subject, repo and signer are required" 2 "${VERIFY}" --subject x
finish

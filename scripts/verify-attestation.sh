#!/usr/bin/env bash
# Verify an artifact's attestations and apply policy to what they say.
#   verify-attestation.sh --subject FILE|oci://IMAGE@DIGEST --repo OWNER/NAME --signer-workflow OWNER/REPO/PATH.yaml
#       [--signer-digest SHA] [--predicate-type URI]... [--fail-on-severity LOW|MEDIUM|HIGH|CRITICAL|NONE]
#       [--min-approvals N] [--require-pinned-inputs]
#       [--signing-path github-attestation|sigstore-keyless-public-rekor] [--bundle-dir DIR]
# Each predicate type is verified with `gh attestation verify`, pinned to the signer workflow (and its commit SHA
# when given), never to a floating tag. With no --predicate-type only SLSA provenance is verified. Policy:
# vulnerability findings at or above --fail-on-severity (default CRITICAL) fail; review evidence needs at least
# --min-approvals approvals (default 0); with --require-pinned-inputs every build input must be SHA/digest pinned.
# On the sigstore-keyless-public-rekor path (private repositories) the artifact's own cosign signature is verified
# first (FILE.sigstore.json beside a file; the registry plus DIR/image.sigstore.json for an image), then each
# predicate from its signed in-toto statement (FILE.*.intoto.json or DIR/image.*.intoto.json). The
# certificate must name the signer workflow, the repository and the GitHub OIDC issuer, and its Build Signer
# Digest must equal --signer-digest. That path has no SLSA provenance predicate: the signature certificate records
# the workflow, commit and trigger instead. Prints a markdown table on stdout; exits 1 if anything failed.
# env: GH_BIN (gh) COSIGN_BIN (cosign).
set -euo pipefail

readonly PROVENANCE=https://slsa.dev/provenance/v1
readonly VULNS=https://in-toto.io/attestation/vulns/v0.1
readonly REVIEW=https://jplimack.github.io/github/predicates/review-evidence/v1
readonly INPUTS=https://jplimack.github.io/github/predicates/build-inputs/v1
readonly KEYLESS=sigstore-keyless-public-rekor
readonly OIDC_ISSUER=https://token.actions.githubusercontent.com
readonly BUILD_SIGNER_DIGEST_OID=1.3.6.1.4.1.57264.1.10

usage() {
  sed -n '2,18p' "${BASH_SOURCE[0]}" >&2
}

# rank <severity> prints a number; higher is worse.
rank() {
  case ${1^^} in
    LOW) echo 1 ;;
    MEDIUM) echo 2 ;;
    HIGH) echo 3 ;;
    CRITICAL) echo 4 ;;
    NONE) echo 99 ;;
    *) echo 0 ;;
  esac
}

# policy <type> <json> prints a failure message, or nothing when the policy holds.
policy() {
  local type=$1 json=$2
  case ${type} in
    "${VULNS}")
      [[ ${FAIL_ON} == NONE ]] && return 0
      local worst
      worst=$(jq -r '[.[].verificationResult.statement.predicate.scanner.result[]?.severity[]?.score // empty | ascii_upcase] | map(select(. != "UNKNOWN")) | .[]' <<<"${json}" |
        while IFS= read -r sev; do echo "$(rank "${sev}") ${sev}"; done | sort -rn | head -1)
      if [[ -n ${worst} && ${worst%% *} -ge $(rank "${FAIL_ON}") ]]; then
        echo "vulnerability findings at ${worst#* } or above ${FAIL_ON}"
      fi
      ;;
    "${REVIEW}")
      local approvals
      approvals=$(jq -r '[.[].verificationResult.statement.predicate.approvals | length] | max // 0' <<<"${json}")
      if ((approvals < MIN_APPROVALS)); then
        echo "${approvals} approval(s), at least ${MIN_APPROVALS} required"
      fi
      ;;
    "${INPUTS}")
      if ${REQUIRE_PINNED}; then
        local unpinned
        unpinned=$(jq -r '[.[].verificationResult.statement.predicate.unpinned | length] | max // 0' <<<"${json}")
        ((unpinned == 0)) || echo "${unpinned} build input(s) are not pinned"
      fi
      ;;
  esac
}

# signer_digest_ok <bundle> <sha>: the bundle's Fulcio certificate carries <sha> as its Build Signer Digest.
signer_digest_ok() {
  local raw
  raw=$(jq -r '.verificationMaterial.certificate.rawBytes // .verificationMaterial.x509CertificateChain.certificates[0].rawBytes // empty' "$1" 2>/dev/null) || return 1
  [[ -n ${raw} ]] || return 1
  base64 -d <<<"${raw}" | openssl x509 -inform DER -noout -text 2>/dev/null |
    grep -A1 -F "${BUILD_SIGNER_DIGEST_OID}:" | tail -1 | grep -qF "$2"
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# keyless_signature: verify the artifact's own signature; prints a table row, returns 1 when it fails.
keyless_signature() {
  local ok=true
  if [[ ${subject} == oci://* ]]; then
    "${cosign}" verify "${identity[@]}" "${subject#oci://}" >/dev/null 2>&1 || ok=false
  elif [[ -f ${sig_bundle} ]]; then
    "${cosign}" verify-blob --bundle "${sig_bundle}" "${identity[@]}" "${subject}" >/dev/null 2>&1 || ok=false
  else
    ok=false
  fi
  if ${ok} && [[ -n ${digest} ]] && ! signer_digest_ok "${sig_bundle}" "${digest}"; then
    echo "| signature | not verified: signer digest is not ${digest} | - |"
    return 1
  fi
  if ${ok}; then
    echo "| signature | verified (sigstore keyless, public Rekor) | ok |"
  else
    echo "| signature | not verified | - |"
    return 1
  fi
}

# keyless_predicate <type>: print the verified statement wrapped like gh's output, or fail. Evidence on the keyless
# path is an in-toto statement file signed with sign-blob (PREFIX.<name>.intoto.json and its .sigstore.json bundle),
# so only its digest is in the public log. Its signature must verify, its subject digest must be the artifact's,
# and every statement beside the subject with this predicate type is tried, since another file can share the prefix.
keyless_predicate() {
  local type=$1 statement want
  if [[ ${subject} == oci://* ]]; then want=${subject##*@sha256:}; else want=$(sha256_of "${subject}"); fi
  for statement in "${prefix}".*.intoto.json; do
    [[ -f ${statement} && -f ${statement}.sigstore.json ]] || continue
    [[ $(jq -r '.predicateType // empty' "${statement}" 2>/dev/null) == "${type}" ]] || continue
    "${cosign}" verify-blob --bundle "${statement}.sigstore.json" "${identity[@]}" "${statement}" >/dev/null 2>&1 || continue
    if [[ -n ${digest} ]]; then signer_digest_ok "${statement}.sigstore.json" "${digest}" || continue; fi
    jq -e --arg d "${want}" 'any(.subject[]?; .digest.sha256 == $d)' "${statement}" >/dev/null 2>&1 || continue
    jq -c '[{verificationResult: {statement: .}}]' "${statement}"
    return 0
  done
  return 1
}

main() {
  local subject='' repo='' workflow='' digest=''
  FAIL_ON=CRITICAL MIN_APPROVALS=0 REQUIRE_PINNED=false
  local -a types=()
  local signing_path=github-attestation bundle_dir=''
  while [[ $# -gt 0 ]]; do
    case $1 in
      --subject) subject=${2:?--subject needs a value}; shift 2 ;;
      --repo) repo=${2:?--repo needs a value}; shift 2 ;;
      --signer-workflow) workflow=${2:?--signer-workflow needs a value}; shift 2 ;;
      --signer-digest) digest=${2:?--signer-digest needs a value}; shift 2 ;;
      --predicate-type) types+=("${2:?--predicate-type needs a value}"); shift 2 ;;
      --fail-on-severity) FAIL_ON=${2:?--fail-on-severity needs a value}; FAIL_ON=${FAIL_ON^^}; shift 2 ;;
      --min-approvals) MIN_APPROVALS=${2:?--min-approvals needs a value}; shift 2 ;;
      --require-pinned-inputs) REQUIRE_PINNED=true; shift ;;
      --signing-path) signing_path=${2:?--signing-path needs a value}; shift 2 ;;
      --bundle-dir) bundle_dir=${2:?--bundle-dir needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${subject} && -n ${repo} && -n ${workflow} ]] || { usage; return 2; }
  [[ ${MIN_APPROVALS} =~ ^[0-9]+$ ]] || { echo "error: --min-approvals must be a number" >&2; return 2; }
  [[ $(rank "${FAIL_ON}") -gt 0 ]] || { echo "error: unknown severity '${FAIL_ON}'" >&2; return 2; }
  [[ ${#types[@]} -gt 0 ]] || types=("${PROVENANCE}")
  case ${signing_path} in github-attestation | "${KEYLESS}") ;; *) echo "error: unknown --signing-path '${signing_path}'" >&2; return 2 ;; esac

  local gh=${GH_BIN:-gh} cosign=${COSIGN_BIN:-cosign} type out failure status=0 prefix='' sig_bundle=''
  local -a identity=()
  if [[ ${signing_path} == "${KEYLESS}" ]]; then
    if [[ ${subject} == oci://* ]]; then
      [[ -n ${bundle_dir} ]] || { echo "error: an oci:// subject on the keyless path needs --bundle-dir" >&2; return 2; }
      [[ ${subject} == *@sha256:* ]] || { echo "error: an oci:// subject must be pinned by digest" >&2; return 2; }
      prefix="${bundle_dir}/image"
    else
      prefix=${subject}
    fi
    sig_bundle="${prefix}.sigstore.json"
    local escaped
    # shellcheck disable=SC2016 # $ is a literal regex metacharacter to escape
    escaped=$(printf '%s' "${workflow}" | sed 's/[][\\.*^$()+?{}|]/\\&/g')
    identity=(--certificate-identity-regexp "^https://github\\.com/${escaped}@" --certificate-oidc-issuer "${OIDC_ISSUER}"
      --certificate-github-workflow-repository "${repo}")
  fi
  echo "| Predicate | Signature | Policy |"
  echo "|---|---|---|"
  if [[ ${signing_path} == "${KEYLESS}" ]]; then keyless_signature || status=1; fi
  for type in "${types[@]}"; do
    if [[ ${signing_path} == "${KEYLESS}" ]]; then
      if [[ ${type} == "${PROVENANCE}" ]]; then
        echo "| \`${type}\` | not produced on the keyless path: the signature certificate records workflow, commit and trigger | - |"
        continue
      fi
      if ! out=$(keyless_predicate "${type}"); then
        echo "| \`${type}\` | not verified | - |"
        status=1
        continue
      fi
    else
      local -a args=(attestation verify "${subject}" --repo "${repo}" --signer-workflow "${workflow}" --predicate-type "${type}" --format json)
      [[ -z ${digest} ]] || args+=(--signer-digest "${digest}")
      if ! out=$("${gh}" "${args[@]}" 2>/dev/null); then
        echo "| \`${type}\` | not verified | - |"
        status=1
        continue
      fi
    fi
    failure=$(policy "${type}" "${out}")
    if [[ -n ${failure} ]]; then
      echo "| \`${type}\` | verified | failed: ${failure} |"
      status=1
    else
      echo "| \`${type}\` | verified | ok |"
    fi
  done
  return "${status}"
}

main "$@"

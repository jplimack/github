#!/usr/bin/env bash
# Sign with cosign keyless on public Sigstore, uploading only hashes to the public Rekor log, and print
# "<what was signed> <rekor log index>" on stdout.
#   cosign-sign.sh --blob FILE [--bundle OUT]               the file itself; bundle defaults to FILE.sigstore.json
#   cosign-sign.sh --image REF@sha256:DIGEST --bundle OUT   the image; the signature is also stored in the registry
#   cosign-sign.sh --predicate FILE --type URI --blob FILE | --image REF@sha256:DIGEST --out STATEMENT
#       evidence: writes an in-toto statement binding the predicate to the subject's digest to STATEMENT and signs
#       that file with sign-blob (bundle STATEMENT.sigstore.json). Never `cosign attest`: an attestation's Rekor
#       entry would make the predicate (SBOM, scan, review, tests) publicly retrievable; a hashedrekord entry holds
#       only the statement's digest, the signature and the certificate.
# Needs an OIDC token (id-token: write). env: COSIGN_BIN (cosign).
set -euo pipefail

usage() {
  sed -n '2,11p' "${BASH_SOURCE[0]}" >&2
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}

# sign_blob <file> <bundle>: sign-blob and print the Rekor log index from the bundle.
sign_blob() {
  "${cosign}" sign-blob --yes --bundle "$2" "$1" >&2
  log_index "$2"
}

log_index() {
  local index
  index=$(jq -r '.verificationMaterial.tlogEntries[0].logIndex // empty' "$1" 2>/dev/null) || index=''
  [[ -n ${index} ]] || { echo "error: $1 records no Rekor entry" >&2; return 1; }
  echo "${index}"
}

main() {
  local blob='' image='' bundle='' predicate='' type='' out='' index
  while [[ $# -gt 0 ]]; do
    case $1 in
      --blob) blob=${2:?--blob needs a value}; shift 2 ;;
      --image) image=${2:?--image needs a value}; shift 2 ;;
      --bundle) bundle=${2:?--bundle needs a value}; shift 2 ;;
      --predicate) predicate=${2:?--predicate needs a value}; shift 2 ;;
      --type) type=${2:?--type needs a value}; shift 2 ;;
      --out) out=${2:?--out needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${blob} || -n ${image} ]] || { usage; return 2; }
  [[ -z ${blob} || -z ${image} ]] || { echo "error: give --blob or --image, not both" >&2; return 2; }
  [[ -z ${image} || ${image} == *@sha256:* ]] || { echo "error: --image must be pinned by digest (name@sha256:...), not a tag" >&2; return 1; }
  [[ -z ${blob} || -f ${blob} ]] || { echo "error: artifact ${blob} not found" >&2; return 1; }
  cosign=${COSIGN_BIN:-cosign}

  if [[ -n ${predicate} ]]; then
    [[ -n ${type} && -n ${out} ]] || { echo "error: --predicate needs --type and --out" >&2; return 2; }
    [[ -f ${predicate} ]] || { echo "error: predicate ${predicate} not found" >&2; return 1; }
    local name digest
    if [[ -n ${image} ]]; then
      name=${image%@*} digest=${image##*@sha256:}
    else
      name=$(basename "${blob}") digest=$(sha256_of "${blob}")
    fi
    jq -n --arg name "${name}" --arg digest "${digest}" --arg type "${type}" --slurpfile predicate "${predicate}" \
      '{_type: "https://in-toto.io/Statement/v1", subject: [{name: $name, digest: {sha256: $digest}}],
        predicateType: $type, predicate: $predicate[0]}' >"${out}"
    index=$(sign_blob "${out}" "${out}.sigstore.json")
    echo "${out} ${index}"
    return 0
  fi

  if [[ -n ${image} ]]; then
    [[ -n ${bundle} ]] || { echo "error: --image needs --bundle" >&2; return 2; }
    "${cosign}" sign --yes --bundle "${bundle}" "${image}" >&2
    index=$(log_index "${bundle}")
    echo "${image} ${index}"
  else
    [[ -n ${bundle} ]] || bundle="${blob}.sigstore.json"
    index=$(sign_blob "${blob}" "${bundle}")
    echo "${blob} ${index}"
  fi
}

main "$@"

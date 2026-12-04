#!/usr/bin/env bash
# Sign an artifact itself (not a predicate) with cosign keyless on public Sigstore, write its Sigstore bundle and
# print "<subject> <rekor log index>" on stdout.
#   cosign-sign.sh --blob FILE [--bundle OUT]           bundle defaults to FILE.sigstore.json
#   cosign-sign.sh --image REF@sha256:DIGEST --bundle OUT   the signature is also stored in the registry
# Needs an OIDC token (id-token: write). env: COSIGN_BIN (cosign).
set -euo pipefail

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" >&2
}

main() {
  local blob='' image='' bundle=''
  while [[ $# -gt 0 ]]; do
    case $1 in
      --blob) blob=${2:?--blob needs a value}; shift 2 ;;
      --image) image=${2:?--image needs a value}; shift 2 ;;
      --bundle) bundle=${2:?--bundle needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${blob} || -n ${image} ]] || { usage; return 2; }
  [[ -z ${blob} || -z ${image} ]] || { echo "error: give --blob or --image, not both" >&2; return 2; }
  local cosign=${COSIGN_BIN:-cosign} subject
  if [[ -n ${image} ]]; then
    [[ ${image} == *@sha256:* ]] || { echo "error: --image must be pinned by digest (name@sha256:...), not a tag" >&2; return 1; }
    [[ -n ${bundle} ]] || { echo "error: --image needs --bundle" >&2; return 2; }
    "${cosign}" sign --yes --bundle "${bundle}" "${image}" >&2
    subject=${image}
  else
    [[ -f ${blob} ]] || { echo "error: artifact ${blob} not found" >&2; return 1; }
    [[ -n ${bundle} ]] || bundle="${blob}.sigstore.json"
    "${cosign}" sign-blob --yes --bundle "${bundle}" "${blob}" >&2
    subject=${blob}
  fi
  local index
  index=$(jq -r '.verificationMaterial.tlogEntries[0].logIndex // empty' "${bundle}" 2>/dev/null) || index=''
  [[ -n ${index} ]] || { echo "error: ${bundle} records no Rekor entry" >&2; return 1; }
  echo "${subject} ${index}"
}

main "$@"

#!/usr/bin/env bash
# Sign one predicate with cosign keyless (Fulcio certificate, Rekor entry on the public Sigstore instance).
#   cosign-attest.sh --predicate FILE --type URI --blob FILE [--bundle OUT]   a file artifact
#   cosign-attest.sh --predicate FILE --type URI --image REF@sha256:DIGEST [--bundle OUT]   an OCI artifact, stored
#       as a referrer; --bundle also writes the Sigstore bundle to OUT
# Needs an OIDC token (id-token: write). env: COSIGN_BIN (cosign).
set -euo pipefail

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" >&2
}

main() {
  local predicate='' type='' blob='' image='' bundle=''
  while [[ $# -gt 0 ]]; do
    case $1 in
      --predicate) predicate=${2:?--predicate needs a value}; shift 2 ;;
      --type) type=${2:?--type needs a value}; shift 2 ;;
      --blob) blob=${2:?--blob needs a value}; shift 2 ;;
      --image) image=${2:?--image needs a value}; shift 2 ;;
      --bundle) bundle=${2:?--bundle needs a value}; shift 2 ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${predicate} && -n ${type} ]] || { usage; return 2; }
  [[ -n ${blob} || -n ${image} ]] || { usage; return 2; }
  [[ -z ${blob} || -z ${image} ]] || { echo "error: give --blob or --image, not both" >&2; return 2; }
  [[ -f ${predicate} ]] || { echo "error: predicate ${predicate} not found" >&2; return 1; }
  local cosign=${COSIGN_BIN:-cosign}

  if [[ -n ${image} ]]; then
    [[ ${image} == *@sha256:* ]] || { echo "error: --image must be pinned by digest (name@sha256:...), not a tag" >&2; return 1; }
    local -a extra=()
    [[ -z ${bundle} ]] || extra=(--bundle "${bundle}")
    "${cosign}" attest --yes --predicate "${predicate}" --type "${type}" "${extra[@]}" "${image}"
  else
    [[ -f ${blob} ]] || { echo "error: artifact ${blob} not found" >&2; return 1; }
    [[ -n ${bundle} ]] || bundle="${blob}.$(basename "${predicate}" .json).sigstore.json"
    "${cosign}" attest-blob --yes --predicate "${predicate}" --type "${type}" --bundle "${bundle}" "${blob}"
    echo "bundle: ${bundle}" >&2
  fi
}

main "$@"

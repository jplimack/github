#!/usr/bin/env bash
# Decide how this run signs, before anything is signed, and print GITHUB_OUTPUT lines `path=` and `backends=`.
#   env: VISIBILITY (github.event.repository.visibility) BACKENDS (github,cosign) SIGNING_PATH (auto)
# github-attestation: GitHub's attestation store plus the requested backends, unchanged.
# sigstore-keyless-public-rekor: GitHub cannot store attestations for a private repository on the free and Team
# plans ("Feature not available"), and GITHUB_TOKEN cannot read the plan, so a private repository signs with
# cosign keyless through public Sigstore (Fulcio + public Rekor) instead: backends become cosign only. Internal
# repositories exist only on Enterprise Cloud, which stores attestations, so they keep the GitHub path. A private
# repository on Enterprise Cloud that wants GitHub's store sets SIGNING_PATH=github-attestation.
set -euo pipefail

readonly GITHUB_PATH=github-attestation KEYLESS_PATH=sigstore-keyless-public-rekor

die() {
  echo "error: $1" >&2
  exit 1
}

main() {
  local visibility=${VISIBILITY:-} backends=${BACKENDS:-github,cosign} want=${SIGNING_PATH:-auto} path
  case ${want} in
    auto)
      case ${visibility} in
        public | internal) path=${GITHUB_PATH} ;;
        private) path=${KEYLESS_PATH} ;;
        '') die "the repository visibility is unknown, so the signing path cannot be chosen; set signing-path" ;;
        *) die "unknown repository visibility '${visibility}'" ;;
      esac
      ;;
    "${GITHUB_PATH}" | "${KEYLESS_PATH}") path=${want} ;;
    *) die "signing-path must be auto, ${GITHUB_PATH} or ${KEYLESS_PATH}, got '${want}'" ;;
  esac
  if [[ ${path} == "${KEYLESS_PATH}" ]]; then
    if [[ ${want} == auto ]]; then
      echo "signing path ${path}: the repository is private and GitHub stores attestations for private repositories only on paid plans; signing with cosign keyless to public Sigstore (Fulcio + public Rekor)" >&2
    else
      echo "signing path ${path}: requested" >&2
    fi
    backends=cosign
  else
    echo "signing path ${path}: ${visibility:-requested} repository, GitHub attestation store and backends ${backends}" >&2
  fi
  echo "path=${path}"
  echo "backends=${backends}"
}

main "$@"

#!/usr/bin/env bash
# Turn a verification subject into something `gh attestation verify` accepts.
#   resolve-subject.sh <subject> <download-directory>
# An https:// URL is downloaded (and its sha256 reported on stderr) and the local path is printed; oci://IMAGE@DIGEST
# is printed unchanged; anything else must be an existing file. A tag-only OCI reference is refused: it can move.
set -euo pipefail

die() {
  echo "error: $1" >&2
  exit 1
}

main() {
  [[ $# -eq 2 ]] || { echo 'usage: resolve-subject.sh <subject> <download-directory>' >&2; return 2; }
  local subject=$1 dir=$2
  case ${subject} in
    oci://*@sha256:*) printf '%s\n' "${subject}" ;;
    oci://*) die "an OCI subject must be pinned by digest (oci://name@sha256:...), not a tag" ;;
    https://*)
      mkdir -p "${dir}"
      local target
      target="${dir}/$(basename "${subject%%\?*}")"
      curl --fail --silent --show-error --location --output "${target}" "${subject}"
      echo "sha256 $(shasum -a 256 "${target}" | cut -d' ' -f1) ${target}" >&2
      printf '%s\n' "${target}"
      ;;
    http://*) die "refusing to download over plain http" ;;
    *)
      [[ -f ${subject} ]] || die "subject file ${subject} not found"
      printf '%s\n' "${subject}"
      ;;
  esac
}

main "$@"

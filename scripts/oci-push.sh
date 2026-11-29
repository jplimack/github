#!/usr/bin/env bash
# Push a Helm chart or a set of files to an OCI registry and print what was pushed.
#   oci-push.sh helm <chart-dir> <oci-repo-base> <work-dir>    prints "<repository> <digest>"
#   oci-push.sh oras <repository> <tag> <artifact-type> <file>...   prints "<repository> <digest>"
# The registry login must already be done. env: HELM_BIN (helm), ORAS_BIN (oras).
set -euo pipefail

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

# digest_of prints the sha256 digest from a "Digest: sha256:..." line on stdin.
digest_of() {
  local digest
  digest=$(grep -m1 -oE 'sha256:[0-9a-f]{64}' || true)
  [[ -n ${digest} ]] || die "the push did not report a digest"
  printf '%s\n' "${digest}"
}

cmd_helm() {
  [[ $# -eq 3 ]] || { usage; return 2; }
  local chart=$1 base=$2 work=$3 helm=${HELM_BIN:-helm}
  [[ -f "${chart}/Chart.yaml" ]] || die "${chart} is not a chart (no Chart.yaml)"
  mkdir -p "${work}"
  "${helm}" package "${chart}" --destination "${work}" >&2
  local package
  package=$(find "${work}" -maxdepth 1 -name '*.tgz' | head -1)
  [[ -n ${package} ]] || die "helm package produced no .tgz in ${work}"
  local output pushed repository digest
  output=$("${helm}" push "${package}" "oci://${base}" 2>&1)
  echo "${output}" >&2
  pushed=$(grep -m1 '^Pushed:' <<<"${output}" | awk '{print $2}' || true)
  [[ -n ${pushed} ]] || die "helm push did not report what it pushed"
  repository=${pushed%:*}
  digest=$(grep -m1 '^Digest:' <<<"${output}" | digest_of)
  printf '%s %s\n' "${repository}" "${digest}"
}

cmd_oras() {
  [[ $# -ge 4 ]] || { usage; return 2; }
  local repository=$1 tag=$2 type=$3 oras=${ORAS_BIN:-oras}
  shift 3
  local file
  for file in "$@"; do
    [[ -e ${file%%:*} ]] || die "file ${file%%:*} not found"
  done
  local output digest
  output=$("${oras}" push "${repository}:${tag}" --artifact-type "${type}" "$@" 2>&1)
  echo "${output}" >&2
  digest=$(grep -m1 '^Digest:' <<<"${output}" | digest_of)
  printf '%s %s\n' "${repository}" "${digest}"
}

main() {
  local sub=${1:-}
  shift || true
  case ${sub} in
    helm) cmd_helm "$@" ;;
    oras) cmd_oras "$@" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

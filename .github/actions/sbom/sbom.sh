#!/usr/bin/env bash
# Generate an SBOM with the pinned syft image through run-tool.sh. The workspace is mounted
# read-only; the SBOM is captured from stdout so nothing in the container is writable.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
readonly RUN_TOOL=${RUN_TOOL:-${HERE}/../../../scripts/run-tool.sh}
readonly LOCK=${LOCK:-${HERE}/../../../tools/images.lock}
readonly WORK=/work
# The shared workflows check this repository out here in the caller's workspace; it is not part of what the
# caller ships, so it stays out of the SBOM (only the one at the root of the target; a deeper .jp is kept).
readonly SELF_CHECKOUT=${SELF_CHECKOUT:-.jp}

usage() {
  echo 'usage: sbom.sh <target> <spdx-json|cyclonedx-json> <output-file>' >&2
  echo '  target: a path in the workspace, or an image reference pinned by digest (name@sha256:...)' >&2
}

# source_args prints the syft source and whether it needs the network, as "<source> <network|none>".
source_args() {
  local target=$1
  if [[ ${target} == *@sha256:* ]]; then
    echo "registry:${target} network"
  elif [[ -d ${target} ]]; then
    echo "dir:${WORK}/${target} none"
  elif [[ -f ${target} ]]; then
    echo "file:${WORK}/${target} none"
  else
    echo "error: '${target}' is neither a workspace path nor an image pinned by digest" >&2
    return 1
  fi
}

main() {
  if [[ $# -ne 3 ]]; then
    usage
    return 1
  fi
  local target=$1 format=$2 out=$3
  case ${format} in spdx-json | cyclonedx-json) ;; *)
    echo "error: format must be spdx-json or cyclonedx-json, got '${format}'" >&2
    return 1
    ;;
  esac

  local source mode flags=() excludes=()
  read -r source mode < <(source_args "${target}")
  [[ ${source} == dir:* ]] && excludes+=(--exclude "./${SELF_CHECKOUT}/**")
  # Registry credentials, when the step sets them, reach syft by name for private images.
  [[ ${mode} == network ]] && flags+=(--network --env SYFT_REGISTRY_AUTH_AUTHORITY
    --env SYFT_REGISTRY_AUTH_USERNAME --env SYFT_REGISTRY_AUTH_PASSWORD)
  "${RUN_TOOL}" --lock "${LOCK}" --tool syft --workspace . "${flags[@]+"${flags[@]}"}" -- \
    scan "${source}" "${excludes[@]+"${excludes[@]}"}" --quiet -o "${format}" >"${out}"
  echo "sbom: ${out} ($(wc -c <"${out}" | tr -d ' ') bytes) from ${target}" >&2
}

main "$@"

#!/usr/bin/env bash
# Scan a workspace path or a digest-pinned image with the pinned Trivy image through run-tool.sh. Writes
# every finding to <outdir>/trivy.json and converts it to <outdir>/trivy.sarif; the gate is a separate step.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
readonly RUN_TOOL=${RUN_TOOL:-${HERE}/../../../scripts/run-tool.sh}
readonly LOCK=${LOCK:-${HERE}/../../../tools/images.lock}
readonly WORK=/work
readonly OUT=/out
readonly CACHE=/cache
# The shared workflows check this repository out into this directory of the caller's workspace (self-checkout).
# Its fixtures are deliberately vulnerable and are not what the caller ships, so a scan never reads it. Only the
# one at the root of the target is skipped: a .jp the caller has deeper in its own tree is still scanned.
readonly SELF_CHECKOUT=${SELF_CHECKOUT:-.jp}

usage() {
  echo 'usage: scan.sh <fs|image> <target> <outdir> <cachedir>' >&2
  echo '  image targets must be pinned by digest (name@sha256:...), never by tag' >&2
}

# skip_path prints the container path of the self-checkout inside a filesystem target.
skip_path() {
  local root=${1%/}
  [[ -z ${root} || ${root} == . ]] && root=''
  echo "${WORK}${root:+/${root}}/${SELF_CHECKOUT}"
}

main() {
  if [[ $# -ne 4 ]]; then
    usage
    return 1
  fi
  local kind=$1 target=$2 outdir=$3 cachedir=$4 scan_args
  case ${kind} in
    fs)
      [[ -e ${target} ]] || { echo "error: '${target}' does not exist" >&2; return 1; }
      scan_args=(fs --skip-dirs "$(skip_path "${target}")" "${WORK}/${target}")
      ;;
    image)
      [[ ${target} == *@sha256:* ]] || { echo "error: image '${target}' is not pinned by digest" >&2; return 1; }
      scan_args=(image --image-src remote "${target}")
      ;;
    *)
      usage
      return 1
      ;;
  esac

  mkdir -p "${outdir}" "${cachedir}"
  outdir=$(cd "${outdir}" && pwd)
  cachedir=$(cd "${cachedir}" && pwd)
  "${RUN_TOOL}" --lock "${LOCK}" --tool trivy --network --mount "${outdir}:${OUT}" --mount "${cachedir}:${CACHE}" \
    --env TRIVY_USERNAME --env TRIVY_PASSWORD -- \
    "${scan_args[0]}" --cache-dir "${CACHE}" --scanners vuln --quiet \
    --format json --output "${OUT}/trivy.json" "${scan_args[@]:1}"
  "${RUN_TOOL}" --lock "${LOCK}" --tool trivy --mount "${outdir}:${OUT}" -- \
    convert --format sarif --output "${OUT}/trivy.sarif" "${OUT}/trivy.json"
}

main "$@"

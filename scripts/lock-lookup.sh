#!/usr/bin/env bash
# Look up one tool in a lock file such as tools/images.lock.
# A line is: <name> <image> <sha256:digest> <verify> [# comment]; blank lines and lines starting with # are skipped.
set -euo pipefail

readonly DIGEST_RE='^sha256:[0-9a-f]{64}$'
readonly IMAGE_RE='^[a-z0-9][a-z0-9._/-]*$'
readonly VERIFY_RE='^(none|gh-attestation:[A-Za-z0-9._-]+|cosign:https://[^=[:space:]]+=[^[:space:]]+)$'

usage() {
  cat >&2 <<'EOF'
usage: lock-lookup.sh [--field name|image|digest|verify|ref|tag] <lock-file> <tool>
Prints the image reference (image@digest) by default.
EOF
}

die() {
  echo "error: $1" >&2
  exit 1
}

main() {
  local field=ref
  while [[ ${1:-} == --* ]]; do
    case $1 in
      --field)
        field=${2:?--field needs a value}
        shift 2
        ;;
      *)
        usage
        return 2
        ;;
    esac
  done
  if [[ $# -ne 2 ]]; then
    usage
    return 2
  fi
  local lock=$1 tool=$2 name image digest verify _ found=0 line
  [[ -f ${lock} ]] || die "lock file ${lock} not found"

  while IFS= read -r line || [[ -n ${line} ]]; do
    [[ -z ${line//[[:space:]]/} || ${line} =~ ^[[:space:]]*# ]] && continue
    read -r name image digest verify _ <<<"${line}"
    [[ ${name} == "${tool}" ]] || continue
    [[ ${found} -eq 0 ]] || die "tool '${tool}' is listed twice in ${lock}"
    found=1
    [[ ${image} =~ ${IMAGE_RE} ]] || die "tool '${tool}': image '${image}' must be a repository without tag or digest"
    [[ ${digest} =~ ${DIGEST_RE} ]] || die "tool '${tool}': '${digest}' is not a sha256 digest"
    [[ ${verify:-} =~ ${VERIFY_RE} ]] || die "tool '${tool}': verify '${verify:-}' must be none, gh-attestation:<owner> or cosign:<issuer>=<identity-regexp>"
    case ${field} in
      name) echo "${name}" ;;
      image) echo "${image}" ;;
      digest) echo "${digest}" ;;
      verify) echo "${verify}" ;;
      ref) echo "${image}@${digest}" ;;
      tag) [[ ${line} =~ tag=([^[:space:]]+) ]] && echo "${BASH_REMATCH[1]}" || echo unknown ;;
      *) die "unknown field '${field}'" ;;
    esac
  done <"${lock}"

  [[ ${found} -eq 1 ]] || die "tool '${tool}' is not listed in ${lock}"
}

main "$@"

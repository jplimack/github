#!/usr/bin/env bash
# Publish every tarball in DIST, exactly as it is, to REGISTRY.
#   env: DIST directory of *.tgz files (required), REGISTRY registry URL (required)
#        ACCESS public|restricted, empty to leave it out (GitHub Packages rejects it)
#        PROVENANCE true adds npm's --provenance, which GitHub Packages rejects
#        NODE_AUTH_TOKEN registry token; empty relies on npm trusted publishing
#        NPM_BIN npm executable (npm), RUNNER_TEMP for the throwaway npmrc
set -euo pipefail

main() {
  : "${DIST:?DIST is required}" "${REGISTRY:?REGISTRY is required}"
  local npm=${NPM_BIN:-npm} npmrc tarball count=0
  local -a extra=()
  npmrc="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/publish.XXXXXX")/npmrc"
  : >"${npmrc}"
  if [[ -n ${NODE_AUTH_TOKEN:-} ]]; then
    # shellcheck disable=SC2016 # npm expands ${NODE_AUTH_TOKEN} itself, so it must stay literal here
    printf '//%s/:_authToken=${NODE_AUTH_TOKEN}\n' "${REGISTRY#https://}" >"${npmrc}"
  fi
  [[ -z ${ACCESS:-} ]] || extra+=(--access "${ACCESS}")
  [[ ${PROVENANCE:-true} != true ]] || extra+=(--provenance)
  for tarball in "${DIST}"/*.tgz; do
    [[ -e ${tarball} ]] || continue
    "${npm}" publish "${tarball}" --userconfig "${npmrc}" --registry "${REGISTRY}" "${extra[@]+"${extra[@]}"}"
    count=$((count + 1))
  done
  if [[ ${count} -eq 0 ]]; then
    echo "error: no *.tgz in ${DIST} to publish" >&2
    return 1
  fi
}

main "$@"

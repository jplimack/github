#!/usr/bin/env bash
# Package a built Rust binary for one target.
#   rust-package.sh <target-triple> <binary-name> <version> <target-dir> <out-dir>
# Reads <target-dir>/<triple>/release/<binary>[.exe] and writes <out-dir>/<binary>_<version>_<triple>.tar.gz
# (.zip for windows targets), with any LICENSE or README from the current directory.
set -euo pipefail

usage() {
  sed -n '2,5p' "${BASH_SOURCE[0]}" >&2
}

main() {
  [[ $# -eq 5 ]] || { usage; return 2; }
  local triple=$1 name=$2 version=$3 target_dir=$4 out=$5
  [[ ${triple} =~ ^[A-Za-z0-9_.-]+$ ]] || { echo "error: unsafe target triple '${triple}'" >&2; return 1; }
  [[ ${name} =~ ^[A-Za-z0-9._-]+$ ]] || { echo "error: unsafe binary name '${name}'" >&2; return 1; }
  local exe=''
  [[ ${triple} != *windows* ]] || exe=.exe
  local binary="${target_dir}/${triple}/release/${name}${exe}"
  [[ -f ${binary} ]] || { echo "error: ${binary} was not built" >&2; return 1; }

  local stage extra archive stem="${name}_${version}_${triple}"
  stage=$(mktemp -d)
  mkdir -p "${out}"
  out=$(cd "${out}" && pwd) # absolute, because the zip step changes directory
  cp "${binary}" "${stage}/"
  for extra in LICENSE LICENSE.md README.md; do
    [[ ! -f ${extra} ]] || cp "${extra}" "${stage}/"
  done
  if [[ -n ${exe} ]]; then
    archive="${out}/${stem}.zip"
    (cd "${stage}" && zip -q -r "${archive}" .)
  else
    archive="${out}/${stem}.tar.gz"
    local -a flags=()
    if tar --version 2>/dev/null | grep -q 'GNU tar'; then
      flags=(--sort=name --mtime='2000-01-01 00:00:00' --owner=0 --group=0 --numeric-owner)
    else
      echo "warning: not GNU tar, so the archive is not byte-reproducible" >&2
    fi
    tar "${flags[@]+"${flags[@]}"}" -C "${stage}" -czf "${archive}" .
  fi
  rm -rf "${stage}"
  echo "${archive}"
}

main "$@"

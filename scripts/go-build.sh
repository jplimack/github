#!/usr/bin/env bash
# Cross-compile a Go binary for one GOOS/GOARCH and package it, reproducibly (-trimpath, no cgo).
#   go-build.sh <os/arch> <binary-name> <version> <package> <ldflags> <out-dir>
# Writes <out-dir>/<binary>_<version>_<os>_<arch>.tar.gz (.zip for windows) holding the binary and any LICENSE or README.
set -euo pipefail

usage() {
  sed -n '2,4p' "${BASH_SOURCE[0]}" >&2
}

main() {
  [[ $# -eq 6 ]] || { usage; return 2; }
  local target=$1 name=$2 version=$3 package=$4 ldflags=$5 out=$6
  [[ ${target} =~ ^[a-z0-9]+/[a-z0-9]+$ ]] || { echo "error: target must be os/arch, got '${target}'" >&2; return 1; }
  [[ ${name} =~ ^[A-Za-z0-9._-]+$ ]] || { echo "error: unsafe binary name '${name}'" >&2; return 1; }
  local goos=${target%/*} goarch=${target#*/} exe=''
  [[ ${goos} != windows ]] || exe=.exe
  local stem="${name}_${version}_${goos}_${goarch}"
  local stage
  stage=$(mktemp -d)
  mkdir -p "${out}"
  out=$(cd "${out}" && pwd) # absolute, because the zip step changes directory

  CGO_ENABLED=0 GOOS=${goos} GOARCH=${goarch} go build -trimpath -ldflags "${ldflags}" -o "${stage}/${name}${exe}" "${package}"
  local extra
  for extra in LICENSE LICENSE.md README.md; do
    [[ ! -f ${extra} ]] || cp "${extra}" "${stage}/"
  done

  local archive
  if [[ ${goos} == windows ]]; then
    archive="${out}/${stem}.zip"
    (cd "${stage}" && zip -q -r "${archive}" .)
  else
    archive="${out}/${stem}.tar.gz"
    # GNU tar can fix the order and metadata, which keeps the archive reproducible. bsdtar (macOS) cannot.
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

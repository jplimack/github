#!/usr/bin/env bash
# Fetch the module zip the Go module proxy serves for a release tag and print workflow outputs for it.
#   go-module-zip.sh <module-prefix> <tag> <out-dir>
# module-prefix is the repository's module path, such as github.com/owner/repo. A tag such as v0.1.0 is the root
# module; pkg/sub/v0.1.0 is the module in pkg/sub. The proxy fetches a new tag on first request, which can take a
# few seconds, so the download is retried (RETRY_SLEEP seconds apart, ATTEMPTS times). Go verifies the zip against
# sum.golang.org before using it. Prints path=, name= and sum= lines. env: GO_BIN (go), ATTEMPTS (6), RETRY_SLEEP (10).
set -euo pipefail

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

main() {
  [[ $# -eq 3 ]] || { usage; return 2; }
  local prefix=$1 tag=$2 out=$3 go=${GO_BIN:-go}
  [[ ${tag} =~ ^([A-Za-z0-9._-]+/)*v[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.+-]+)?$ ]] || { echo "error: '${tag}' is not a release tag like v1.2.3 or pkg/sub/v1.2.3" >&2; return 1; }
  [[ ${prefix} =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._~-]+)+$ ]] || { echo "error: '${prefix}' is not a module path" >&2; return 1; }

  local version=${tag##*/} dir=${tag%/*}
  [[ ${dir} != "${tag}" ]] || dir=''
  local module="${prefix}${dir:+/${dir}}"
  mkdir -p "${out}"
  local json="${out}/download.json" attempt=1 attempts=${ATTEMPTS:-6}
  until (cd "${out}" && "${go}" mod download -json "${module}@${version}") >"${json}"; do
    ((attempt < attempts)) || { echo "error: the module proxy has no ${module}@${version} after ${attempts} attempts" >&2; return 1; }
    attempt=$((attempt + 1))
    sleep "${RETRY_SLEEP:-10}"
  done

  local name zip
  name="$(basename "${prefix}")${dir:+-${dir//\//-}}-${version}.zip"
  zip=$(jq -r .Zip "${json}")
  [[ -f ${zip} ]] || { echo "error: the proxy download reported no zip file" >&2; return 1; }
  cp "${zip}" "${out}/${name}"
  echo "path=${out}/${name}"
  echo "name=${name}"
  echo "sum=$(jq -r .Sum "${json}")"
}

main "$@"

#!/usr/bin/env bash
# Write SHA256SUMS for every regular file in a release directory, listing names relative to it, sorted.
#   release-checksums.sh <dir>
# An existing SHA256SUMS is replaced, and never lists itself.
set -euo pipefail

readonly SUMS=SHA256SUMS

usage() {
  echo 'usage: release-checksums.sh <dir>' >&2
}

main() {
  [[ $# -eq 1 ]] || { usage; return 2; }
  local dir=$1
  [[ -d ${dir} ]] || { echo "error: ${dir} is not a directory" >&2; return 1; }
  rm -f "${dir}/${SUMS}"
  local -a files=()
  local file
  while IFS= read -r file; do
    files+=("${file#"${dir}"/}")
  done < <(find "${dir}" -maxdepth 1 -type f | sort)
  [[ ${#files[@]} -gt 0 ]] || { echo "error: no files in ${dir}" >&2; return 1; }
  (cd "${dir}" && if command -v sha256sum >/dev/null 2>&1; then sha256sum "${files[@]}"; else shasum -a 256 "${files[@]}"; fi >"${SUMS}")
  echo "wrote ${dir}/${SUMS} for ${#files[@]} file(s)" >&2
}

main "$@"

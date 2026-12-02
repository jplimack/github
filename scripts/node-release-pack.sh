#!/usr/bin/env bash
# Produce the tarballs node-release signs and publishes, into OUT_DIR, from the current directory.
#   env: OUT_DIR where the tarballs end up (required)
#        PACK_COMMAND shell command that builds and packs; empty runs `npm pack` for the package here
#        TARBALL_DIR where PACK_COMMAND leaves its *.tgz files, relative to the current directory (dist)
# The files are copied byte for byte, so what is signed and published is exactly what the command packed.
set -euo pipefail

main() {
  : "${OUT_DIR:?OUT_DIR is required}"
  local pack=${PACK_COMMAND:-} dir=${TARBALL_DIR:-dist} found=0 f
  mkdir -p "${OUT_DIR}"
  if [[ -z ${pack} ]]; then
    npm pack --pack-destination "${OUT_DIR}"
  else
    bash -euo pipefail -c "${pack}"
    for f in "${dir}"/*.tgz; do
      [[ -e ${f} ]] || continue
      cp -p "${f}" "${OUT_DIR}/"
      found=$((found + 1))
    done
    if [[ ${found} -eq 0 ]]; then
      echo "error: pack-command left no *.tgz in ${dir}" >&2
      return 1
    fi
  fi
  local sum=sha256sum
  command -v sha256sum >/dev/null 2>&1 || sum='shasum -a 256'
  (cd "${OUT_DIR}" && ${sum} -- *.tgz) | sed 's/^/packed: /'
}

main "$@"

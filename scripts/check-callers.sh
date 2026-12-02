#!/usr/bin/env bash
# Lint tests/callers/*.yaml, the copies of the real callers' jobs (scripts/sync-callers.sh), against the
# reusable workflows of this checkout. An input a caller passes that no longer exists, a missing required
# input, a wrong type or an unknown secret fails here, before the floating tag moves.
set -euo pipefail

main() {
  cd "${REPO_ROOT:-.}"
  local dir=${CALLERS_DIR:-tests/callers} f
  local -a files=()
  for f in "${dir}"/*.yaml; do
    [[ -e ${f} ]] && files+=("${f}")
  done
  if [[ ${#files[@]} -eq 0 ]]; then
    echo "error: no caller copies in ${dir}; run scripts/sync-callers.sh" >&2
    return 1
  fi
  local -a config=()
  [[ ! -f ${dir}/.actionlint.yaml ]] || config=(-config-file "${dir}/.actionlint.yaml")
  actionlint "${config[@]+"${config[@]}"}" "${files[@]}"
  echo "ok: ${#files[@]} caller copies match the reusable workflows"
}

main "$@"

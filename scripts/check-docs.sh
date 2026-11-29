#!/usr/bin/env bash
# Every reusable workflow and composite action needs docs/<name>.md and a README index entry.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
STATUS=0

fail() {
  echo "error: $1" >&2
  STATUS=1
}

list_names() {
  local wf dir
  for wf in "${ROOT}"/.github/workflows/*.yaml; do
    [[ -e ${wf} ]] || continue
    if [[ $(basename "${wf}") != test-* ]] && grep -Eq '^[[:space:]]+workflow_call:' "${wf}"; then
      basename "${wf}" .yaml
    fi
  done
  for dir in "${ROOT}"/.github/actions/*/; do
    [[ -d ${dir} ]] && basename "${dir}"
  done
  return 0
}

main() {
  local name
  while IFS= read -r name; do
    [[ -f "${ROOT}/docs/${name}.md" ]] || fail "'${name}' has no docs/${name}.md"
    grep -Fq "docs/${name}.md" "${ROOT}/README.md" 2>/dev/null || fail "README.md does not index docs/${name}.md"
  done < <(list_names)
  if [[ ${STATUS} -eq 0 ]]; then
    echo "ok: every reusable workflow and action is documented and indexed"
  fi
  return "${STATUS}"
}

main "$@"

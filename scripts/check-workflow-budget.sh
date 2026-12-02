#!/usr/bin/env bash
# GitHub rejects a workflow run that references more than 50 reusable workflows, counting nested calls
# ("too many workflows are referenced"). Fail when any entry workflow (one with a trigger other than
# workflow_call) references more than BUDGET unique reusable workflows, so the failure shows up locally
# before GitHub refuses to start the run.
set -euo pipefail

readonly ROOT=${REPO_ROOT:-.}
readonly BUDGET=${WORKFLOW_BUDGET:-40}
readonly DIR="${ROOT}/.github/workflows"
STATUS=0

# refs <file> prints the reusable workflow file names the jobs of <file> call, one per line.
# A call into this repository by `tx0tx/github/.github/workflows/x.yaml@ref` is counted as x.yaml.
refs() {
  yq -r '.jobs[].uses // ""' "$1" | { grep -E '\.github/workflows/[^/@]+\.ya?ml' || true; } |
    sed -E 's#.*\.github/workflows/([^/@]+\.ya?ml).*#\1#'
}

# closure <file> prints every unique reusable workflow reachable from <file>, nested calls included.
closure() {
  local -a queue=("$1") seen=()
  local cur next
  while ((${#queue[@]})); do
    cur=${queue[0]}
    queue=("${queue[@]:1}")
    while IFS= read -r next; do
      [[ -n ${next} && -f "${DIR}/${next}" ]] || continue
      [[ " ${seen[*]-} " == *" ${next} "* ]] && continue
      seen+=("${next}")
      queue+=("${next}")
    done < <(refs "${DIR}/${cur}")
  done
  printf '%s\n' "${seen[@]+"${seen[@]}"}"
}

# is_entry succeeds when the workflow has a trigger other than workflow_call.
is_entry() {
  [[ $(yq -r '[.on | ((select(tag == "!!map") | keys | .[]), (select(tag == "!!str")), (select(tag == "!!seq") | .[]))] | map(select(. != "workflow_call")) | length' "$1") -gt 0 ]]
}

main() {
  local f name count
  for f in "${DIR}"/*.yaml; do
    [[ -e ${f} ]] || continue
    is_entry "${f}" || continue
    name=$(basename "${f}")
    count=$(closure "${name}" | grep -c . || true)
    echo "${name}: ${count} reusable workflows (budget ${BUDGET})"
    if ((count > BUDGET)); then
      echo "error: ${name} references ${count} reusable workflows, budget is ${BUDGET} (GitHub's hard limit is 50); split it into shards (docs/repo-ci.md)" >&2
      STATUS=1
    fi
  done
  return "${STATUS}"
}

main "$@"

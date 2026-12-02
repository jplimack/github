#!/usr/bin/env bash
# Print "<area>=true|false" for every area in ci/areas.tsv, then areas=<JSON object of the same>, from the files
# changed between two commits.
# A change to the "shared" area, or an empty/zero base, turns every area on.
set -euo pipefail

readonly AREAS_FILE=${AREAS_FILE:-ci/areas.tsv}
readonly ZERO_SHA=0000000000000000000000000000000000000000
readonly SHARED_AREA=shared

usage() {
  echo 'usage: changes.sh <base-sha|""> <head-sha> [--all]' >&2
}

# read_areas prints the distinct area names, in file order.
read_areas() {
  local area _
  while IFS=$'\t' read -r area _; do
    [[ -z ${area} || ${area} == \#* ]] || echo "${area}"
  done <"${AREAS_FILE}" | awk '!seen[$0]++'
}

# area_matches <area> <file> succeeds when the file matches one of the area's globs.
area_matches() {
  local want=$1 file=$2 area glob
  while IFS=$'\t' read -r area glob; do
    # shellcheck disable=SC2053 # the glob must stay unquoted to match as a pattern
    if [[ ${area} == "${want}" && ${file} == ${glob} ]]; then
      return 0
    fi
  done <"${AREAS_FILE}"
  return 1
}

main() {
  if [[ $# -lt 2 || $# -gt 3 ]]; then
    usage
    return 1
  fi
  local base=$1 head=$2 force_all=false
  [[ ${3:-} == --all ]] && force_all=true
  [[ -z ${base} || ${base} == "${ZERO_SHA}" ]] && force_all=true

  local files=() file
  if ! ${force_all}; then
    while IFS= read -r file; do
      [[ -n ${file} ]] && files+=("${file}")
    done < <(git diff --name-only "${base}" "${head}")
  fi

  local area changed
  local -A result=()
  while IFS= read -r area; do
    changed=${force_all}
    if ! ${changed}; then
      for file in "${files[@]+"${files[@]}"}"; do
        if area_matches "${area}" "${file}"; then
          changed=true
          break
        fi
      done
    fi
    result[${area}]=${changed}
  done < <(read_areas)

  if [[ ${result[${SHARED_AREA}]:-false} == true ]]; then
    for area in "${!result[@]}"; do result[${area}]=true; done
  fi
  local json='{}'
  while IFS= read -r area; do
    echo "${area}=${result[${area}]}"
    json=$(jq -c --arg a "${area}" --argjson v "${result[${area}]}" '. + {($a): $v}' <<<"${json}")
  done < <(read_areas)
  # One output carrying every area, so a workflow reads fromJSON(needs.changes.outputs.areas).<area>.
  echo "areas=${json}"
}

main "$@"

#!/usr/bin/env bash
# Build a release-please config from release-please/presets and caller overrides, and check a committed file.
#   merge-release-config.sh build    --preset NAME [--overrides JSON]
#   merge-release-config.sh check    --preset NAME [--overrides JSON] --file PATH
#   merge-release-config.sh floating --preset NAME --input auto|true|false
# Layers, later wins: base.json, the preset (and what it "extends"), the overrides. Objects merge key by key,
# arrays and scalars replace, and an override value of null deletes the key (used to drop the "." package).
set -euo pipefail

readonly PRESET_NAME_RE='^[a-z][a-z0-9-]*$'
readonly MAX_EXTENDS_DEPTH=5
readonly FLOATING_PRESETS='actions'
PRESETS_DIR=${RELEASE_PRESETS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/release-please/presets}

# shellcheck disable=SC2016 # a jq program, its $variables are jq's
readonly JQ_MERGE='
def merge($a; $b):
  if ($a | type) == "object" and ($b | type) == "object" then
    reduce ($b | keys_unsorted[]) as $k ($a;
      if $b[$k] == null then del(.[$k]) else .[$k] = merge($a[$k]; $b[$k]) end)
  else $b end;
'

usage() {
  cat >&2 <<'EOF'
usage: merge-release-config.sh build    --preset NAME [--overrides JSON]
       merge-release-config.sh check    --preset NAME [--overrides JSON] --file PATH
       merge-release-config.sh floating --preset NAME --input auto|true|false
EOF
}

die() {
  echo "error: $1" >&2
  return 1
}

preset_file() {
  [[ $1 =~ ${PRESET_NAME_RE} ]] || die "invalid preset name '$1'" || return 1
  local file="${PRESETS_DIR}/$1.json"
  [[ -f ${file} ]] || die "unknown preset '$1' (expected one of: $(cd "${PRESETS_DIR}" && printf '%s ' *.json | sed 's/\.json//g'))" || return 1
  printf '%s' "${file}"
}

# resolve_preset <name> <depth>: the preset's own layers with "extends" followed, as one JSON object.
resolve_preset() {
  local name=$1 depth=$2 file parent
  ((depth <= MAX_EXTENDS_DEPTH)) || die "preset '${name}' extends too deeply" || return 1
  file=$(preset_file "${name}") || return 1
  parent=$(jq -r '.extends // empty' "${file}")
  if [[ -z ${parent} ]]; then
    jq 'del(.extends)' "${file}"
    return 0
  fi
  jq -n "${JQ_MERGE}"' merge($parent; $own)' \
    --argjson parent "$(resolve_preset "${parent}" "$((depth + 1))")" \
    --argjson own "$(jq 'del(.extends)' "${file}")"
}

build() {
  local preset=$1 overrides=$2
  jq -e 'type == "object"' <<<"${overrides}" >/dev/null 2>&1 || die "overrides must be a JSON object" || return 1
  local base layer
  base=$(preset_file base) || return 1
  layer=$(resolve_preset "${preset}" 0) || return 1
  jq -n "${JQ_MERGE}"' merge(merge($base; $layer); $overrides)' \
    --argjson base "$(jq . "${base}")" --argjson layer "${layer}" --argjson overrides "${overrides}"
}

canonical() {
  jq -S .
}

cmd_check() {
  local preset=$1 overrides=$2 file=$3 expected
  [[ -f ${file} ]] || die "${file} does not exist; generate it with: merge-release-config.sh build --preset ${preset}" || return 1
  expected=$(build "${preset}" "${overrides}") || return 1
  if diff <(canonical <<<"${expected}") <(canonical <"${file}") >&2; then
    echo "ok: ${file} matches preset '${preset}'"
    return 0
  fi
  echo "error: ${file} differs from preset '${preset}' plus overrides (diff above: < expected, > committed)" >&2
  return 1
}

cmd_floating() {
  local preset=$1 input=$2 word
  case ${input} in
    true | false) echo "${input}" ;;
    auto)
      for word in ${FLOATING_PRESETS}; do
        if [[ ${word} == "${preset}" ]]; then echo true; return 0; fi
      done
      echo false
      ;;
    *) die "floating-tags must be auto, true or false" ;;
  esac
}

main() {
  local cmd=${1:-} preset='' overrides='{}' file='' input=auto
  [[ $# -gt 0 ]] && shift
  while [[ $# -gt 0 ]]; do
    [[ $# -ge 2 ]] || { usage; return 1; }
    case $1 in
      --preset) preset=$2 ;;
      --overrides) overrides=$2 ;;
      --file) file=$2 ;;
      --input) input=$2 ;;
      *) usage; return 1 ;;
    esac
    shift 2
  done
  [[ -n ${overrides} ]] || overrides='{}'
  [[ -n ${preset} ]] || { usage; return 1; }
  case ${cmd} in
    build) build "${preset}" "${overrides}" ;;
    check) [[ -n ${file} ]] || { usage; return 1; }; cmd_check "${preset}" "${overrides}" "${file}" ;;
    floating) cmd_floating "${preset}" "${input}" ;;
    *) usage; return 1 ;;
  esac
}

main "$@"

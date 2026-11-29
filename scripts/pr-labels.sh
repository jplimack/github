#!/usr/bin/env bash
# Decide which labels a pull request gets, from git alone (no API calls).
#
#   compute --base REF --head REF [--areas FILE] [--types] [--breaking]
#           [--size-xs N] [--size-s N] [--size-m N] [--size-l N] [--exclude GLOB]...
#       prints the desired labels, one per line: size/*, complexity/*, area/*, and with the flags type/*, breaking
#   diff --current FILE --desired FILE --managed "PREFIX PREFIX"
#       prints "+label" for labels to add and "-label" for labels to remove; only labels under a managed
#       prefix are ever removed, so labels set by people or other tools are untouched
#   color LABEL
#       prints the hex color used when the label has to be created
#
# Complexity score (see docs/pr-labeler.md): the sum of the points below; 0-1 low, 2-4 medium, 5+ high.
#   files changed      1-4: 0   5-19: 1   20-49: 2   50+: 3
#   directories        1-2: 0   3-5: 1    6-10: 2    11+: 3     (first two path levels)
#   workflow files changed +2; permissions lines changed +1 more
#   dependency manifests or lockfiles changed +1
#   breaking-change marker in a commit message +2
#   code lines >= 100 with tests below 20% of code +1, with no test lines at all +2
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly DIFF_STATS="${SCRIPT_DIR}/diff-stats.sh"

readonly DEFAULT_SIZE_XS=50 DEFAULT_SIZE_S=250 DEFAULT_SIZE_M=1000 DEFAULT_SIZE_L=2500
readonly FILES_STEPS=(5 20 50) DIRS_STEPS=(3 6 11)
readonly MEDIUM_SCORE=2 HIGH_SCORE=5
readonly WORKFLOW_POINTS=2 PERMISSION_POINTS=1 DEPENDENCY_POINTS=1 BREAKING_POINTS=2
readonly UNTESTED_MIN_CODE_LINES=100 LOW_TEST_PERCENT=20 LOW_TEST_POINTS=1 NO_TEST_POINTS=2
readonly CONVENTIONAL_TYPES='feat|fix|perf|refactor|test|build|ci|chore|docs|style|revert'

usage() {
  echo 'usage: pr-labels.sh compute|diff|color ... (see the header of this script)' >&2
}

# glob_matches <path> <glob> matches the full path or its base name; `*` also matches `/`.
glob_matches() {
  # shellcheck disable=SC2053 # the glob must stay unquoted to match as a pattern
  [[ $1 == $2 || ${1##*/} == $2 ]]
}

matches_any() { # path glob...
  local path=$1 glob
  shift
  for glob in "$@"; do
    glob_matches "${path}" "${glob}" && return 0
  done
  return 1
}

readonly TEST_GLOBS=('*_test.go' '*.test.*' '*.spec.*' '*test.sh' 'test/*' 'tests/*' '*/test/*' '*/tests/*' '*__tests__/*')
readonly DOC_GLOBS=('*.md' 'docs/*' 'LICENSE')
readonly DEPENDENCY_GLOBS=('go.mod' 'go.sum' 'package.json' 'package-lock.json' 'pnpm-lock.yaml' 'yarn.lock' 'Cargo.toml' 'Cargo.lock' 'requirements*.txt' 'pyproject.toml' 'poetry.lock' 'Gemfile' 'Gemfile.lock' 'composer.json' 'composer.lock')
readonly WORKFLOW_GLOBS=('.github/workflows/*' '.github/actions/*')

# step_points <value> <step>... counts how many thresholds the value reaches.
step_points() {
  local value=$1 points=0 step
  shift
  for step in "$@"; do
    [[ ${value} -ge ${step} ]] && points=$((points + 1))
  done
  echo "${points}"
}

size_label() { # lines xs s m l
  local lines=$1 xs=$2 s=$3 m=$4 l=$5
  if [[ ${lines} -lt ${xs} ]]; then echo size/XS
  elif [[ ${lines} -lt ${s} ]]; then echo size/S
  elif [[ ${lines} -lt ${m} ]]; then echo size/M
  elif [[ ${lines} -lt ${l} ]]; then echo size/L
  else echo size/XL
  fi
}

# area_labels <areas-file> <path>... prints each matching area/<name> once.
area_labels() {
  local areas=$1 label glob path
  shift
  [[ -f ${areas} ]] || return 0
  for path in "$@"; do
    while IFS=$'\t' read -r label glob; do
      [[ -z ${label} || ${label} == \#* || -z ${glob} ]] && continue
      if glob_matches "${path}" "${glob}"; then echo "area/${label}"; fi
    done <"${areas}"
  done | awk '!seen[$0]++'
}

# permissions_changed <base> <head> succeeds when a workflow diff adds or removes a permissions line.
permissions_changed() {
  git diff -U0 --no-renames "$1...$2" -- .github/workflows .github/actions |
    grep -Eq '^[+-][[:space:]]*(permissions:|[a-z-]+:[[:space:]]*(write|read|none)[[:space:]]*$)'
}

has_breaking() { # subjects bodies
  grep -Eq "^(${CONVENTIONAL_TYPES})(\\([^)]*\\))?!:" <<<"$1" || grep -Eq '^BREAKING[ -]CHANGE' <<<"$2"
}

type_labels() { # subjects
  local subject
  while IFS= read -r subject; do
    if [[ ${subject} =~ ^(${CONVENTIONAL_TYPES})(\([^\)]*\))?!?: ]]; then
      echo "type/${BASH_REMATCH[1]}"
    fi
  done <<<"$1" | awk '!seen[$0]++'
}

complexity_label() { # score
  if [[ $1 -ge ${HIGH_SCORE} ]]; then echo complexity/high
  elif [[ $1 -ge ${MEDIUM_SCORE} ]]; then echo complexity/medium
  else echo complexity/low
  fi
}

cmd_compute() {
  local base='' head='' areas='' types=false breaking=false
  local xs=${DEFAULT_SIZE_XS} s=${DEFAULT_SIZE_S} m=${DEFAULT_SIZE_M} l=${DEFAULT_SIZE_L}
  local -a excludes=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --base) base=${2:?--base needs a value}; shift 2 ;;
      --head) head=${2:?--head needs a value}; shift 2 ;;
      --areas) areas=${2:?--areas needs a value}; shift 2 ;;
      --types) types=true; shift ;;
      --breaking) breaking=true; shift ;;
      --size-xs) xs=${2:?}; shift 2 ;;
      --size-s) s=${2:?}; shift 2 ;;
      --size-m) m=${2:?}; shift 2 ;;
      --size-l) l=${2:?}; shift 2 ;;
      --exclude) excludes+=(--exclude "${2:?--exclude needs a value}"); shift 2 ;;
      *) usage; return 1 ;;
    esac
  done
  [[ -n ${base} && -n ${head} ]] || { usage; return 1; }

  local added deleted path counted dir
  local lines=0 files=0 code=0 tests=0 workflow=0 dependency=0
  local -a paths=()
  local -A dirs=()
  while IFS=$'\t' read -r added deleted path counted; do
    [[ -n ${path} ]] || continue
    paths+=("${path}")
    dir=.
    [[ ${path} == */* ]] && dir=$(cut -d/ -f1-2 <<<"${path%/*}")
    dirs["${dir}"]=1
    matches_any "${path}" "${DEPENDENCY_GLOBS[@]}" && dependency=1
    matches_any "${path}" "${WORKFLOW_GLOBS[@]}" && workflow=1
    [[ ${counted} -eq 1 ]] || continue
    files=$((files + 1))
    lines=$((lines + added + deleted))
    if matches_any "${path}" "${TEST_GLOBS[@]}"; then
      tests=$((tests + added + deleted))
    elif ! matches_any "${path}" "${DOC_GLOBS[@]}"; then
      code=$((code + added + deleted))
    fi
  done < <("${DIFF_STATS}" --files "${excludes[@]+"${excludes[@]}"}" "${base}" "${head}")

  local subjects bodies
  subjects=$(git log --format=%s "${base}..${head}")
  bodies=$(git log --format=%b "${base}..${head}")

  local score=0 is_breaking=false
  score=$((score + $(step_points "${files}" "${FILES_STEPS[@]}") + $(step_points "${#dirs[@]}" "${DIRS_STEPS[@]}")))
  if [[ ${workflow} -eq 1 ]]; then
    score=$((score + WORKFLOW_POINTS))
    permissions_changed "${base}" "${head}" && score=$((score + PERMISSION_POINTS))
  fi
  score=$((score + dependency * DEPENDENCY_POINTS))
  has_breaking "${subjects}" "${bodies}" && is_breaking=true
  ${is_breaking} && score=$((score + BREAKING_POINTS))
  if [[ ${code} -ge ${UNTESTED_MIN_CODE_LINES} ]]; then
    if [[ ${tests} -eq 0 ]]; then
      score=$((score + NO_TEST_POINTS))
    elif [[ $((tests * 100)) -lt $((code * LOW_TEST_PERCENT)) ]]; then
      score=$((score + LOW_TEST_POINTS))
    fi
  fi

  size_label "${lines}" "${xs}" "${s}" "${m}" "${l}"
  complexity_label "${score}"
  area_labels "${areas}" "${paths[@]+"${paths[@]}"}"
  ${types} && type_labels "${subjects}"
  if ${breaking} && ${is_breaking}; then echo breaking; fi
  return 0
}

cmd_diff() {
  local current='' desired='' managed=''
  while [[ $# -gt 0 ]]; do
    case $1 in
      --current) current=${2:?}; shift 2 ;;
      --desired) desired=${2:?}; shift 2 ;;
      --managed) managed=${2-}; shift 2 ;;
      *) usage; return 1 ;;
    esac
  done
  [[ -f ${current} && -f ${desired} ]] || { usage; return 1; }
  local label prefix
  local -a prefixes
  read -r -a prefixes <<<"${managed}"
  while IFS= read -r label; do
    [[ -n ${label} ]] && ! grep -Fxq -- "${label}" "${current}" && echo "+${label}"
  done <"${desired}"
  while IFS= read -r label; do
    [[ -n ${label} ]] || continue
    for prefix in "${prefixes[@]+"${prefixes[@]}"}"; do
      if [[ ${label} == "${prefix}"* ]] && ! grep -Fxq -- "${label}" "${desired}"; then
        echo "-${label}"
      fi
    done
  done <"${current}"
  return 0
}

cmd_color() {
  case ${1:-} in
    size/XS | complexity/low) echo 2da44e ;;
    size/S) echo 7bc96f ;;
    size/M | complexity/medium) echo e6b800 ;;
    size/L) echo f0883e ;;
    size/XL | complexity/high | breaking) echo d1242f ;;
    area/*) echo 0969da ;;
    type/*) echo 8250df ;;
    *) echo ededed ;;
  esac
}

main() {
  local cmd=${1:-}
  [[ $# -gt 0 ]] && shift
  case ${cmd} in
    compute) cmd_compute "$@" ;;
    diff) cmd_diff "$@" ;;
    color) cmd_color "$@" ;;
    *) usage; return 1 ;;
  esac
}

main "$@"

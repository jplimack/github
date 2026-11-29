#!/usr/bin/env bash
# Changed-line statistics for a pull request, from `git diff --numstat` (no API calls).
# Compares the merge base of BASE and HEAD with HEAD, so commits that landed on the base branch
# after the PR branched are not counted. Lockfiles and generated files are excluded from the counts.
#
#   --files    (default) one line per changed file: added<TAB>deleted<TAB>path<TAB>counted(1|0)
#   --summary  key=value lines: lines, additions, deletions, files, counted-files
set -euo pipefail

# Globs matched against the full path and the base name; `*` also matches `/`.
readonly DEFAULT_EXCLUDES=(
  '*.lock'
  'package-lock.json'
  'pnpm-lock.yaml'
  'npm-shrinkwrap.json'
  'go.sum'
  'Cargo.lock'
  'poetry.lock'
  'Pipfile.lock'
  'Gemfile.lock'
  'composer.lock'
  '*.min.js'
  '*.min.css'
  '*.pb.go'
  '*.pb.gw.go'
  '*_generated.go'
  '*.generated.*'
  '.codemogger/*'
)

usage() {
  echo 'usage: diff-stats.sh [--exclude GLOB]... [--no-default-excludes] [--files|--summary] BASE HEAD' >&2
}

EXCLUDES=()

# is_excluded <path> succeeds when the path matches an exclude glob.
is_excluded() {
  local path=$1 glob
  for glob in "${EXCLUDES[@]+"${EXCLUDES[@]}"}"; do
    # shellcheck disable=SC2053 # the glob must stay unquoted to match as a pattern
    if [[ ${path} == ${glob} || ${path##*/} == ${glob} ]]; then
      return 0
    fi
  done
  return 1
}

# numstat prints added<TAB>deleted<TAB>path<TAB>counted for every changed file.
# Binary files report "-" and count as zero lines.
numstat() {
  local base=$1 head=$2 added deleted path counted
  git rev-parse --verify --quiet "${base}^{commit}" >/dev/null || { echo "error: unknown revision: ${base}" >&2; return 1; }
  git rev-parse --verify --quiet "${head}^{commit}" >/dev/null || { echo "error: unknown revision: ${head}" >&2; return 1; }
  while IFS=$'\t' read -r -d '' added deleted path; do
    [[ ${added} == - ]] && added=0
    [[ ${deleted} == - ]] && deleted=0
    counted=1
    is_excluded "${path}" && counted=0
    printf '%s\t%s\t%s\t%s\n' "${added}" "${deleted}" "${path}" "${counted}"
  done < <(git diff --numstat -z --no-renames "${base}...${head}")
}

summarize() {
  awk -F'\t' '
    NF < 4 { next }
    { files++ }
    $4 == 1 { counted++; add += $1; del += $2 }
    END {
      printf "lines=%d\nadditions=%d\ndeletions=%d\nfiles=%d\ncounted-files=%d\n", add + del, add, del, files, counted
    }'
}

main() {
  local mode=files use_defaults=true
  local -a positional=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --exclude)
        [[ $# -ge 2 ]] || { usage; return 1; }
        EXCLUDES+=("$2")
        shift 2
        ;;
      --no-default-excludes) use_defaults=false; shift ;;
      --files) mode=files; shift ;;
      --summary) mode=summary; shift ;;
      -h | --help) usage; return 0 ;;
      -*) usage; return 1 ;;
      *) positional+=("$1"); shift ;;
    esac
  done
  [[ ${#positional[@]} -eq 2 ]] || { usage; return 1; }
  ${use_defaults} && EXCLUDES+=("${DEFAULT_EXCLUDES[@]}")

  local stats
  stats=$(numstat "${positional[0]}" "${positional[1]}")
  if [[ ${mode} == summary ]]; then
    summarize <<<"${stats}"
  elif [[ -n ${stats} ]]; then
    printf '%s\n' "${stats}"
  fi
}

main "$@"

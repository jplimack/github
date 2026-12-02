#!/usr/bin/env bash
# The linter table of the lint workflow: which image tool, entrypoint and arguments each linter uses.
#   lint-tool.sh plan <comma list>                      JSON array of the selected linters
#   lint-tool.sh meta <linter>                          tool, entrypoint, takes-files, findings-exit (tab separated)
#   lint-tool.sh args <linter> <workdir> [range]        arguments before the files, one per line; a commit range
#                                                       makes gitleaks scan those commits (git) instead of the tree (dir)
# A linter's config path comes from the environment variable LINT_CONFIG_<LINTER> (dashes become underscores).
set -euo pipefail

readonly LINTERS=(shellcheck shfmt yamllint hadolint markdownlint gitleaks editorconfig-checker)

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

is_known() {
  local name
  for name in "${LINTERS[@]}"; do
    [[ ${name} == "$1" ]] && return 0
  done
  return 1
}

cmd_plan() {
  [[ $# -eq 1 ]] || { usage; return 2; }
  local item selected=()
  while IFS= read -r item; do
    item=${item//[[:space:]]/}
    [[ -n ${item} ]] || continue
    is_known "${item}" || die "unknown linter '${item}'; choose from ${LINTERS[*]}"
    selected+=("${item}")
  done < <(tr ',' '\n' <<<"$1")
  [[ ${#selected[@]} -gt 0 ]] || { echo '[]'; return 0; }
  printf '%s\n' "${selected[@]}" | sort -u | jq -R . | jq -sc .
}

cmd_meta() {
  [[ $# -eq 1 ]] || { usage; return 2; }
  case $1 in
    shellcheck) printf 'shellcheck\t\tyes\t1\n' ;;
    shfmt) printf 'shfmt\t\tyes\t1\n' ;;
    yamllint) printf 'chart-testing\tyamllint\tyes\t1\n' ;;
    hadolint) printf 'hadolint\t/bin/hadolint\tyes\t1\n' ;;
    markdownlint) printf 'markdownlint\t\tyes\t1\n' ;;
    gitleaks) printf 'gitleaks\t\tno\t1\n' ;;
    editorconfig-checker) printf 'editorconfig-checker\t/usr/bin/editorconfig-checker\tyes\t1\n' ;;
    *) die "unknown linter '$1'" ;;
  esac
}

emit() {
  printf '%s\n' "$@"
}

config_for() { # linter
  local var
  var="LINT_CONFIG_$(tr 'a-z-' 'A-Z_' <<<"$1")"
  printf '%s' "${!var:-}"
}

# gitleaks_config <workdir> <config> writes a gitleaks config that extends the caller's own (or the defaults) and
# allowlists the .jp directory at the workspace root (a nested .jp of the caller's own is still scanned), and prints its path relative to workdir. The lint workflow checks this repository
# out into .jp inside the caller's workspace, and gitleaks scans the whole directory: without this it reports the
# leaks planted in this repository's own test fixtures as the caller's.
gitleaks_config() {
  local workdir=$1 config=$2 file="${1}/.jp/gitleaks-lint.toml"
  {
    echo "# Written by the lint workflow: the caller config plus the shared workflows' own checkout."
    echo '[extend]'
    if [[ -n ${config} ]]; then
      printf 'path = "/work/%s"\n' "${config}"
    else
      echo 'useDefault = true'
    fi
    echo
    echo '[allowlist]'
    echo 'description = "the checkout of tx0tx/github that holds the lint workflow and its fixtures"'
    echo "paths = ['''^\\.jp/''']"
  } >"${file}"
  printf '.jp/gitleaks-lint.toml'
}

cmd_args() {
  [[ $# -ge 2 ]] || { usage; return 2; }
  local linter=$1 workdir=$2 range=${3:-} config f
  is_known "${linter}" || die "unknown linter '${linter}'"
  config=$(config_for "${linter}")
  case ${linter} in
    shellcheck)
      emit -f; emit gcc
      [[ -z ${config} ]] || { emit --rcfile; emit "./${config}"; }
      ;;
    shfmt) emit -d ;;
    yamllint)
      emit -f; emit parsable
      if [[ -n ${config} ]]; then
        emit -c; emit "./${config}"
      else
        local found=false
        for f in .yamllint .yamllint.yaml .yamllint.yml; do
          [[ -f "${workdir}/${f}" ]] && found=true
        done
        if [[ ${found} == false ]]; then emit -d; emit relaxed; fi
      fi
      ;;
    hadolint)
      emit --no-color
      [[ -z ${config} ]] || { emit --config; emit "./${config}"; }
      ;;
    markdownlint) [[ -z ${config} ]] || { emit --config; emit "./${config}"; } ;;
    gitleaks)
      if [[ -n ${range} ]]; then emit git; else emit dir; fi
      emit --no-banner; emit --no-color; emit --redact; emit --verbose
      if [[ -d ${workdir}/.jp ]]; then
        emit --config; emit "./$(gitleaks_config "${workdir}" "${config}")"
      elif [[ -n ${config} ]]; then
        emit --config; emit "./${config}"
      fi
      [[ -z ${range} ]] || emit "--log-opts=${range}"
      emit .
      ;;
    editorconfig-checker)
      emit -no-color
      [[ -z ${config} ]] || { emit -config; emit "./${config}"; }
      ;;
  esac
}

main() {
  local sub=${1:-}
  [[ $# -gt 0 ]] && shift
  case ${sub} in
    plan) cmd_plan "$@" ;;
    meta) cmd_meta "$@" ;;
    args) cmd_args "$@" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

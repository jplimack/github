#!/usr/bin/env bash
# The linter table of the lint workflow: which image tool, entrypoint and arguments each linter uses.
#   lint-tool.sh plan <comma list>                      JSON array of the selected linters
#   lint-tool.sh meta <linter>                          tool, entrypoint, takes-files, findings-exit (tab separated)
#   lint-tool.sh args <linter> <workdir> [history range] arguments before the files, one per line
#   lint-tool.sh findings                               reads a job-outputs JSON on stdin, prints the linters with findings
# A linter's config path comes from the environment variable LINT_CONFIG_<LINTER> (dashes become underscores).
set -euo pipefail

readonly LINTERS=(shellcheck shfmt yamllint hadolint markdownlint gitleaks editorconfig-checker)
readonly FINDINGS_PREFIX=findings-

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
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

cmd_args() {
  [[ $# -ge 2 ]] || { usage; return 2; }
  local linter=$1 workdir=$2 history=${3:-false} range=${4:-} config f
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
      if [[ ${history} == true ]]; then emit git; else emit dir; fi
      emit --no-banner; emit --no-color; emit --redact; emit --verbose
      [[ -z ${config} ]] || { emit --config; emit "./${config}"; }
      [[ ${history} != true || -z ${range} ]] || emit "--log-opts=${range}"
      emit .
      ;;
    editorconfig-checker)
      emit -no-color
      [[ -z ${config} ]] || { emit -config; emit "./${config}"; }
      ;;
  esac
}

cmd_findings() {
  jq -r --arg p "${FINDINGS_PREFIX}" 'to_entries | map(select(.key | startswith($p)) | select(.value == "true") | .key[($p | length):]) | sort | join(",")'
}

main() {
  local sub=${1:-}
  [[ $# -gt 0 ]] && shift
  case ${sub} in
    plan) cmd_plan "$@" ;;
    meta) cmd_meta "$@" ;;
    args) cmd_args "$@" ;;
    findings) cmd_findings ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

#!/usr/bin/env bash
# The Helm checks of the helm-lint workflow, each run from a digest-pinned official image through run-tool.sh.
#   helm-check.sh plan <comma list>                            JSON array of the selected checks
#   helm-check.sh charts <dir>                                 chart directories (holding Chart.yaml), one per line
#   helm-check.sh run <check> <charts-dir> <kube-version> [kube-linter-config]
# run checks every chart under charts-dir from the current directory. Exit 0 clean, 1 findings,
# 2 the tool or its image could not run. Set RUN_TOOL to replace scripts/run-tool.sh in tests.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly LOCK="${SCRIPT_DIR}/../tools/images.lock"
readonly RUN_TOOL_BIN=${RUN_TOOL:-${SCRIPT_DIR}/run-tool.sh}
readonly CHECKS=(lint kubeconform kube-linter ct helm-docs)
readonly FINDINGS_EXIT=1
readonly RENDER_DIR=.helm-rendered

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 2
}

is_known() {
  local name
  for name in "${CHECKS[@]}"; do
    [[ ${name} == "$1" ]] && return 0
  done
  return 1
}

cmd_plan() {
  local list=${1:-} item
  local -a picked=()
  while IFS= read -r item; do
    item=${item//[[:space:]]/}
    [[ -z ${item} ]] && continue
    is_known "${item}" || die "unknown check '${item}' (known: ${CHECKS[*]})"
    picked+=("${item}")
  done < <(tr ',' '\n' <<<"${list}")
  if [[ ${#picked[@]} -eq 0 ]]; then
    echo '[]'
    return 0
  fi
  printf '%s\n' "${picked[@]}" | sort -u | jq -R . | jq -sc .
}

cmd_charts() {
  local dir=${1:?charts dir is required}
  [[ -d ${dir} ]] || return 0
  find "${dir}" -name Chart.yaml -not -path '*/charts/*/charts/*' -print | sed 's|/Chart.yaml$||' | sort
}

# tool <name> <entrypoint> <flags...> -- <args...> runs one tool on the current directory.
tool() {
  local name=$1 entrypoint=$2
  shift 2
  "${RUN_TOOL_BIN}" --lock "${LOCK}" --tool "${name}" --workspace . --entrypoint "${entrypoint}" --summary --annotate "$@"
}

check_chart() {
  local check=$1 chart=$2 kube=$3 klconf=$4 name
  name=$(basename "${chart}")
  case ${check} in
    lint)
      tool helm /usr/bin/helm -- lint "${chart}" --strict
      ;;
    kubeconform)
      local out="${RENDER_DIR}/${name}"
      rm -rf "${out}"
      tool helm /usr/bin/helm --write -- template "${name}" "${chart}" --output-dir "${out}" >/dev/null
      local rc=0
      tool kubeconform /kubeconform --network -- -strict -summary -ignore-missing-schemas -kubernetes-version "${kube}" "${out}" || rc=$?
      rm -rf "${out}"
      return "${rc}"
      ;;
    kube-linter)
      if [[ -n ${klconf} ]]; then
        tool kube-linter /kube-linter -- lint "${chart}" --config "${klconf}"
      else
        tool kube-linter /kube-linter -- lint "${chart}"
      fi
      ;;
    ct)
      tool chart-testing /usr/local/bin/ct -- lint --charts "${chart}" --validate-maintainers=false --check-version-increment=false
      ;;
    helm-docs)
      tool helm-docs /usr/bin/helm-docs --write -- --chart-search-root "${chart}"
      git diff --exit-code --stat -- "${chart}"
      ;;
  esac
}

cmd_run() {
  [[ $# -ge 3 ]] || { usage; return 2; }
  local check=$1 dir=$2 kube=$3 klconf=${4:-}
  is_known "${check}" || die "unknown check '${check}'"
  local chart rc status=0 count=0
  while IFS= read -r chart; do
    [[ -n ${chart} ]] || continue
    count=$((count + 1))
    echo "== ${check}: ${chart}" >&2
    rc=0
    check_chart "${check}" "${chart}" "${kube}" "${klconf}" || rc=$?
    if ((rc == FINDINGS_EXIT)); then
      status=${FINDINGS_EXIT}
    elif ((rc != 0)); then
      echo "error: ${check} could not run on ${chart} (exit ${rc})" >&2
      return 2
    fi
  done < <(cmd_charts "${dir}")
  ((count > 0)) || echo "no charts found under ${dir}" >&2
  return "${status}"
}

main() {
  local sub=${1:-}
  shift || true
  case ${sub} in
    plan) cmd_plan "$@" ;;
    charts) cmd_charts "$@" ;;
    run) cmd_run "$@" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

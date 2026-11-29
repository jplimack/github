#!/usr/bin/env bash
# Run a tool from a digest-pinned image listed in a lock file, with a locked-down docker invocation.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly CONTAINER_WORKDIR=/work
readonly CONTAINER_TMP=/tmp
readonly PIDS_LIMIT=512
readonly SUMMARY_MAX_LINES=200
TMP_LOG=""

usage() {
  cat >&2 <<'EOF'
usage: run-tool.sh --lock <file> --tool <name> [options] [-- tool args...]
  --workspace DIR     directory mounted at /work (default .)
  --write             mount the workspace read-write (default read-only)
  --network           allow network access (default none)
  --entrypoint PATH   override the image entrypoint
  --log FILE          also write the tool output to FILE
  --summary           append the tool output to the job summary
  --annotate          turn file:line:col: findings in the output into error annotations
  --mount SPEC        extra docker volume host:container[:ro] (repeatable), for caches and output dirs
  --env NAME          pass environment variable NAME through (repeatable), for registry credentials
  --args-file FILE    read more tool arguments from FILE, one per line, after the ones given after --
EOF
}

die() {
  echo "error: $1" >&2
  exit 1
}

# verify_image <verify-spec> <ref> checks a publisher attestation when the lock lists one.
verify_image() {
  local spec=$1 ref=$2 issuer identity
  case ${spec} in
    none) ;;
    gh-attestation:*)
      gh attestation verify "oci://${ref}" --owner "${spec#gh-attestation:}" >&2
      ;;
    cosign:*)
      issuer=${spec#cosign:}
      identity=${issuer#*=}
      issuer=${issuer%%=*}
      cosign verify --certificate-oidc-issuer "${issuer}" --certificate-identity-regexp "${identity}" "${ref}" >&2
      ;;
  esac
}

emit_outputs() { # image digest
  [[ -z ${GITHUB_OUTPUT:-} ]] && return 0
  {
    echo "image=$1"
    echo "digest=$2"
  } >>"${GITHUB_OUTPUT}"
}

# record_use <tool> <image> <digest> <status> <log-file|''> <with-output> notes the run for later build-inputs.
record_use() {
  local tool=$1 image=$2 digest=$3 status=$4 log=$5 with_output=$6
  if [[ -n ${RUNNER_TEMP:-} ]]; then
    printf '%s\t%s\t%s\n' "${tool}" "${image}" "${digest}" >>"${RUNNER_TEMP}/jp-tools-used.tsv"
  fi
  [[ -z ${GITHUB_STEP_SUMMARY:-} ]] && return 0
  {
    # shellcheck disable=SC2016 # backticks are markdown, not command substitution
    printf -- '- tool `%s` ran from `%s@%s` (exit %s)\n' "${tool}" "${image}" "${digest}" "${status}"
    if [[ ${with_output} == true && -s ${log} ]]; then
      printf '\n```text\n'
      head -n "${SUMMARY_MAX_LINES}" "${log}"
      printf '```\n\n'
    fi
  } >>"${GITHUB_STEP_SUMMARY}"
}

main() {
  local lock='' tool='' workspace=. write=false network=false entrypoint='' log='' summary=false annotate=false args_file=''
  local extra=() file_args=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --lock) lock=${2:?--lock needs a value}; shift 2 ;;
      --tool) tool=${2:?--tool needs a value}; shift 2 ;;
      --workspace) workspace=${2:?--workspace needs a value}; shift 2 ;;
      --write) write=true; shift ;;
      --network) network=true; shift ;;
      --entrypoint) entrypoint=${2:?--entrypoint needs a value}; shift 2 ;;
      --log) log=${2:?--log needs a value}; shift 2 ;;
      --summary) summary=true; shift ;;
      --annotate) annotate=true; shift ;;
      --mount) extra+=(--volume "${2:?--mount needs a value}"); shift 2 ;;
      --env) extra+=(--env "${2:?--env needs a value}"); shift 2 ;;
      --args-file) args_file=${2:?--args-file needs a value}; shift 2 ;;
      --) shift; break ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${lock} && -n ${tool} ]] || { usage; return 2; }

  local image digest verify ref mount net line status=0
  image=$("${SCRIPT_DIR}/lock-lookup.sh" --field image "${lock}" "${tool}")
  digest=$("${SCRIPT_DIR}/lock-lookup.sh" --field digest "${lock}" "${tool}")
  verify=$("${SCRIPT_DIR}/lock-lookup.sh" --field verify "${lock}" "${tool}")
  ref="${image}@${digest}"
  [[ -d ${workspace} ]] || die "workspace ${workspace} is not a directory"
  workspace=$(cd "${workspace}" && pwd)

  verify_image "${verify}" "${ref}"
  emit_outputs "${image}" "${digest}"

  mount="${workspace}:${CONTAINER_WORKDIR}"
  [[ ${write} == true ]] || mount+=":ro"
  net=none
  [[ ${network} == true ]] && net=bridge

  local args=(run --rm --cap-drop ALL --security-opt no-new-privileges --read-only
    --pids-limit "${PIDS_LIMIT}" --network "${net}" --user "$(id -u):$(id -g)"
    --tmpfs "${CONTAINER_TMP}:rw,mode=1777" --env "HOME=${CONTAINER_TMP}"
    --volume "${mount}" --workdir "${CONTAINER_WORKDIR}")
  args+=("${extra[@]+"${extra[@]}"}")
  [[ -z ${entrypoint} ]] || args+=(--entrypoint "${entrypoint}")
  if [[ -n ${args_file} ]]; then
    [[ -f ${args_file} ]] || die "args file ${args_file} not found"
    while IFS= read -r line || [[ -n ${line} ]]; do
      [[ -z ${line} ]] || file_args+=("${line}")
    done <"${args_file}"
  fi
  args+=("${ref}" "$@" "${file_args[@]+"${file_args[@]}"}")

  if [[ -z ${log} && (${summary} == true || ${annotate} == true) ]]; then
    TMP_LOG=$(mktemp)
    trap 'rm -f "${TMP_LOG}"' EXIT
    log=${TMP_LOG}
  fi
  echo "run-tool: ${tool} from ${ref} (network ${net}, workspace $([[ ${write} == true ]] && echo rw || echo ro))" >&2
  if [[ -n ${log} ]]; then
    set +e
    docker "${args[@]}" 2>&1 | tee "${log}"
    status=${PIPESTATUS[0]}
    set -e
  else
    docker "${args[@]}" || status=$?
  fi
  [[ ${annotate} == true ]] && "${SCRIPT_DIR}/annotate.sh" <"${log}"
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "exit-code=${status}" >>"${GITHUB_OUTPUT}"
  record_use "${tool}" "${image}" "${digest}" "${status}" "${log}" "${summary}"
  return "${status}"
}

main "$@"

#!/usr/bin/env bash
# Verify an artifact's attestations and apply policy to what they say.
#   verify-attestation.sh --subject FILE|oci://IMAGE@DIGEST --repo OWNER/NAME --signer-workflow OWNER/REPO/PATH.yaml
#       [--signer-digest SHA] [--predicate-type URI]... [--fail-on-severity LOW|MEDIUM|HIGH|CRITICAL|NONE]
#       [--min-approvals N] [--require-pinned-inputs]
# Each predicate type is verified with `gh attestation verify`, pinned to the signer workflow (and its commit SHA
# when given), never to a floating tag. With no --predicate-type only SLSA provenance is verified. Policy:
# vulnerability findings at or above --fail-on-severity (default CRITICAL) fail; review evidence needs at least
# --min-approvals approvals (default 0); with --require-pinned-inputs every build input must be SHA/digest pinned.
# Prints a markdown table on stdout; exits 1 if anything failed. env: GH_BIN (gh).
set -euo pipefail

readonly PROVENANCE=https://slsa.dev/provenance/v1
readonly VULNS=https://in-toto.io/attestation/vulns/v0.1
readonly REVIEW=https://jplimack.github.io/github/predicates/review-evidence/v1
readonly INPUTS=https://jplimack.github.io/github/predicates/build-inputs/v1

usage() {
  sed -n '2,10p' "${BASH_SOURCE[0]}" >&2
}

# rank <severity> prints a number; higher is worse.
rank() {
  case ${1^^} in
    LOW) echo 1 ;;
    MEDIUM) echo 2 ;;
    HIGH) echo 3 ;;
    CRITICAL) echo 4 ;;
    NONE) echo 99 ;;
    *) echo 0 ;;
  esac
}

# policy <type> <json> prints a failure message, or nothing when the policy holds.
policy() {
  local type=$1 json=$2
  case ${type} in
    "${VULNS}")
      [[ ${FAIL_ON} == NONE ]] && return 0
      local worst
      worst=$(jq -r '[.[].verificationResult.statement.predicate.scanner.result[]?.severity[]?.score // empty | ascii_upcase] | map(select(. != "UNKNOWN")) | .[]' <<<"${json}" |
        while IFS= read -r sev; do echo "$(rank "${sev}") ${sev}"; done | sort -rn | head -1)
      if [[ -n ${worst} && ${worst%% *} -ge $(rank "${FAIL_ON}") ]]; then
        echo "vulnerability findings at ${worst#* } or above ${FAIL_ON}"
      fi
      ;;
    "${REVIEW}")
      local approvals
      approvals=$(jq -r '[.[].verificationResult.statement.predicate.approvals | length] | max // 0' <<<"${json}")
      if ((approvals < MIN_APPROVALS)); then
        echo "${approvals} approval(s), at least ${MIN_APPROVALS} required"
      fi
      ;;
    "${INPUTS}")
      if ${REQUIRE_PINNED}; then
        local unpinned
        unpinned=$(jq -r '[.[].verificationResult.statement.predicate.unpinned | length] | max // 0' <<<"${json}")
        ((unpinned == 0)) || echo "${unpinned} build input(s) are not pinned"
      fi
      ;;
  esac
}

main() {
  local subject='' repo='' workflow='' digest=''
  FAIL_ON=CRITICAL MIN_APPROVALS=0 REQUIRE_PINNED=false
  local -a types=()
  while [[ $# -gt 0 ]]; do
    case $1 in
      --subject) subject=${2:?--subject needs a value}; shift 2 ;;
      --repo) repo=${2:?--repo needs a value}; shift 2 ;;
      --signer-workflow) workflow=${2:?--signer-workflow needs a value}; shift 2 ;;
      --signer-digest) digest=${2:?--signer-digest needs a value}; shift 2 ;;
      --predicate-type) types+=("${2:?--predicate-type needs a value}"); shift 2 ;;
      --fail-on-severity) FAIL_ON=${2:?--fail-on-severity needs a value}; FAIL_ON=${FAIL_ON^^}; shift 2 ;;
      --min-approvals) MIN_APPROVALS=${2:?--min-approvals needs a value}; shift 2 ;;
      --require-pinned-inputs) REQUIRE_PINNED=true; shift ;;
      -h | --help) usage; return 0 ;;
      *) usage; return 2 ;;
    esac
  done
  [[ -n ${subject} && -n ${repo} && -n ${workflow} ]] || { usage; return 2; }
  [[ ${MIN_APPROVALS} =~ ^[0-9]+$ ]] || { echo "error: --min-approvals must be a number" >&2; return 2; }
  [[ $(rank "${FAIL_ON}") -gt 0 ]] || { echo "error: unknown severity '${FAIL_ON}'" >&2; return 2; }
  [[ ${#types[@]} -gt 0 ]] || types=("${PROVENANCE}")

  local gh=${GH_BIN:-gh} type out failure status=0
  echo "| Predicate | Signature | Policy |"
  echo "|---|---|---|"
  for type in "${types[@]}"; do
    local -a args=(attestation verify "${subject}" --repo "${repo}" --signer-workflow "${workflow}" --predicate-type "${type}" --format json)
    [[ -z ${digest} ]] || args+=(--signer-digest "${digest}")
    if ! out=$("${gh}" "${args[@]}" 2>/dev/null); then
      echo "| \`${type}\` | not verified | - |"
      status=1
      continue
    fi
    failure=$(policy "${type}" "${out}")
    if [[ -n ${failure} ]]; then
      echo "| \`${type}\` | verified | failed: ${failure} |"
      status=1
    else
      echo "| \`${type}\` | verified | ok |"
    fi
  done
  return "${status}"
}

main "$@"

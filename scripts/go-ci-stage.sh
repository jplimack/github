#!/usr/bin/env bash
# Run one go-ci stage (test, fuzz, integration, e2e, vuln) from the current directory.
# Configuration arrives through GO_CI_* environment variables set by .github/workflows/go-ci.yaml.
set -euo pipefail

readonly DEFAULT_PACKAGES=./...
readonly COVERAGE_FILE=coverage.out

usage() {
  echo 'usage: go-ci-stage.sh test|fuzz|integration|e2e|vuln' >&2
}

die() {
  echo "error: $1" >&2
  return 1
}

# split <string> prints each whitespace-separated word on its own line.
split() {
  local -a words
  read -ra words <<<"$1"
  [[ ${#words[@]} -eq 0 ]] || printf '%s\n' "${words[@]}"
}

# export_env exports KEY=VALUE lines from GO_CI_STAGE_ENV.
export_env() {
  local line
  while IFS= read -r line; do
    [[ -z ${line} ]] && continue
    [[ ${line} == *=* ]] || die "env line '${line}' is not KEY=VALUE"
    export "${line?}"
  done <<<"${GO_CI_STAGE_ENV:-}"
}

stage_test() {
  local -a args=(go test) pkgs flags
  [[ ${GO_CI_RACE:-true} == true ]] && args+=(-race)
  [[ ${GO_CI_COVERAGE:-true} == true ]] && args+=(-covermode=atomic "-coverprofile=${COVERAGE_FILE}")
  [[ -n ${GO_CI_TEST_TIMEOUT:-} ]] && args+=(-timeout "${GO_CI_TEST_TIMEOUT}")
  mapfile -t flags < <(split "${GO_CI_TEST_FLAGS:-}")
  mapfile -t pkgs < <(split "${GO_CI_PACKAGES:-${DEFAULT_PACKAGES}}")
  "${args[@]}" "${flags[@]+"${flags[@]}"}" "${pkgs[@]}"

  [[ ${GO_CI_COVERAGE:-true} == true ]] || return 0
  local total
  total=$(go tool cover -func="${COVERAGE_FILE}" | tail -n 1)
  echo "${total}"
  [[ -n ${GO_CI_COVERAGE_MIN:-} ]] || return 0
  local percent
  percent=$(awk '{ gsub("%", "", $NF); print $NF }' <<<"${total}")
  if awk -v got="${percent}" -v min="${GO_CI_COVERAGE_MIN}" 'BEGIN { exit !(got + 0 < min + 0) }'; then
    die "coverage ${percent}% is below coverage-min ${GO_CI_COVERAGE_MIN}%"
  fi
}

stage_fuzz() {
  [[ -n ${GO_CI_FUZZ_TIME:-} ]] || die 'fuzz-time is empty'
  local -a pkgs
  mapfile -t pkgs < <(split "${GO_CI_FUZZ_PACKAGES:-${DEFAULT_PACKAGES}}")
  local pkg target found=0
  while IFS= read -r pkg; do
    while IFS= read -r target; do
      found=$((found + 1))
      echo "fuzzing ${pkg} ${target} for ${GO_CI_FUZZ_TIME}"
      go test -run '^$' -fuzz "^${target}\$" -fuzztime "${GO_CI_FUZZ_TIME}" "${pkg}"
    done < <(go test -list '^Fuzz' "${pkg}" | grep '^Fuzz' || true)
  done < <(go list "${pkgs[@]}")
  echo "fuzzed ${found} target(s)"
}

stage_integration() {
  if [[ -n ${GO_CI_COMPOSE_FILE:-} ]]; then
    docker compose -f "${GO_CI_COMPOSE_FILE}" up -d --wait
    # shellcheck disable=SC2064 # the compose file is fixed when the trap is set
    trap "docker compose -f '${GO_CI_COMPOSE_FILE}' down -v" EXIT
  fi
  export_env
  if [[ -n ${GO_CI_INTEGRATION:-} ]]; then
    bash -c "${GO_CI_INTEGRATION}"
  elif [[ -n ${GO_CI_INTEGRATION_TAGS:-} ]]; then
    local -a pkgs
    mapfile -t pkgs < <(split "${GO_CI_INTEGRATION_PACKAGES:-${DEFAULT_PACKAGES}}")
    go test -tags "${GO_CI_INTEGRATION_TAGS}" "${pkgs[@]}"
  else
    die 'integration needs a command or integration-tags'
  fi
}

stage_e2e() {
  [[ -n ${GO_CI_E2E:-} ]] || die 'e2e command is empty'
  export_env
  [[ -z ${GO_CI_E2E_SETUP:-} ]] || bash -c "${GO_CI_E2E_SETUP}"
  bash -c "${GO_CI_E2E}"
}

stage_vuln() {
  go run "golang.org/x/vuln/cmd/govulncheck@${GO_CI_GOVULNCHECK_VERSION:?}" ./...
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  case $1 in
    test | fuzz | integration | e2e | vuln) "stage_$1" ;;
    *)
      usage
      return 1
      ;;
  esac
}

main "$@"

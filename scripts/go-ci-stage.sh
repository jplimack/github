#!/usr/bin/env bash
# Run one go-ci stage (test, fuzz, integration, e2e, vuln) from the current directory.
# Configuration arrives through GO_CI_* environment variables set by .github/workflows/go-ci.yaml.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
# shellcheck source=ci-lib.sh
source "${HERE}/ci-lib.sh"

readonly DEFAULT_PACKAGES=./...
readonly COVERAGE_FILE=coverage.out

usage() {
  echo 'usage: go-ci-stage.sh test|fuzz|integration|e2e|vuln' >&2
}


readonly GOTESTSUM_MODULE=gotest.tools/gotestsum
readonly DEFAULT_GOTESTSUM_VERSION=v1.13.0
readonly DEFAULT_REPORT_DIR=.go-ci-reports
readonly TEST_FORMATS=(github-actions testname pkgname pkgname-and-test-fails testdox standard-verbose standard-quiet dots dots-v2 plain)

# valid_format succeeds when the test output format is one gotestsum (or plain go test) can produce.
valid_format() {
  local f
  for f in "${TEST_FORMATS[@]}"; do
    [[ ${f} == "$1" ]] && return 0
  done
  return 1
}

# report_test_results writes the job summary and the inline annotations for a go test -json file.
report_test_results() {
  local json=$1
  [[ -f ${json} ]] || return 0
  if [[ ${GO_CI_TEST_SUMMARY:-true} == true && -n ${GITHUB_STEP_SUMMARY:-} ]]; then
    "${HERE}/go-test-summary.sh" summary "${json}" >>"${GITHUB_STEP_SUMMARY}" || true
  fi
  if [[ ${GO_CI_TEST_ANNOTATIONS:-true} == true ]]; then
    "${HERE}/go-test-summary.sh" annotations "${json}" . "${GO_CI_MODULE_DIR:-.}" || true
  fi
}

stage_test() {
  local -a args=() pkgs flags
  [[ ${GO_CI_RACE:-true} == true ]] && args+=(-race)
  [[ ${GO_CI_COVERAGE:-true} == true ]] && args+=(-covermode=atomic "-coverprofile=${COVERAGE_FILE}")
  [[ -n ${GO_CI_TEST_TIMEOUT:-} ]] && args+=(-timeout "${GO_CI_TEST_TIMEOUT}")
  mapfile -t flags < <(split "${GO_CI_TEST_FLAGS:-}")
  mapfile -t pkgs < <(split "${GO_CI_PACKAGES:-${DEFAULT_PACKAGES}}")

  local format=${GO_CI_TEST_FORMAT:-github-actions}
  valid_format "${format}" || die "test-format '${format}' is not one of ${TEST_FORMATS[*]}"
  if [[ ${format} == plain ]]; then
    go test "${args[@]+"${args[@]}"}" "${flags[@]+"${flags[@]}"}" "${pkgs[@]}"
  else
    local report_dir=${GO_CI_REPORT_DIR:-${DEFAULT_REPORT_DIR}} status=0
    mkdir -p "${report_dir}"
    go run "${GOTESTSUM_MODULE}@${GO_CI_GOTESTSUM_VERSION:-${DEFAULT_GOTESTSUM_VERSION}}" \
      --format "${format}" --format-hide-empty-pkg \
      --jsonfile "${report_dir}/test.json" --junitfile "${report_dir}/junit.xml" \
      -- "${args[@]+"${args[@]}"}" "${flags[@]+"${flags[@]}"}" "${pkgs[@]}" || status=$?
    report_test_results "${report_dir}/test.json"
    [[ ${status} -eq 0 ]] || return "${status}"
  fi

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
  export_env "${GO_CI_STAGE_ENV:-}"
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
  export_env "${GO_CI_STAGE_ENV:-}"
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

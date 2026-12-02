#!/usr/bin/env bash
# Run one go-ci stage (test, fuzz, integration, e2e, vuln) or the postgres helper from the current directory.
# Configuration arrives through GO_CI_* environment variables set by .github/workflows/go-ci.yaml.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
# shellcheck source=ci-lib.sh
source "${HERE}/ci-lib.sh"

readonly DEFAULT_PACKAGES=./...
readonly COVERAGE_FILE=coverage.out

usage() {
  echo 'usage: go-ci-stage.sh test|fuzz|integration|e2e|vuln|postgres|corpus-digest' >&2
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
  export_env "${GO_CI_STAGE_ENV:-}"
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

  if [[ ${GO_CI_COVERAGE:-true} != true ]]; then
    [[ -z ${GO_CI_COVERAGE_PACKAGE_MIN:-} ]] || die 'coverage-package-min needs coverage: true'
    return 0
  fi
  local total
  total=$(go tool cover -func="${COVERAGE_FILE}" | tail -n 1)
  echo "${total}"
  if [[ -n ${GO_CI_COVERAGE_MIN:-} ]]; then
    local percent
    percent=$(awk '{ gsub("%", "", $NF); print $NF }' <<<"${total}")
    if awk -v got="${percent}" -v min="${GO_CI_COVERAGE_MIN}" 'BEGIN { exit !(got + 0 < min + 0) }'; then
      die "coverage ${percent}% is below coverage-min ${GO_CI_COVERAGE_MIN}%"
    fi
  fi
  check_package_coverage
}

# check_package_coverage applies the coverage-package-min rules to the profile.
check_package_coverage() {
  [[ -n ${GO_CI_COVERAGE_PACKAGE_MIN:-} ]] || return 0
  "${HERE}/go-coverage-gate.sh" "${COVERAGE_FILE}" "$(go list -m)" "${GO_CI_COVERAGE_PACKAGE_MIN}"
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

# stage_corpus_digest prints a short digest of the fuzz corpus directory (paths and contents), or `empty`
# when there is nothing in it. The fuzz cache is keyed on it.
stage_corpus_digest() {
  local dir=${GO_CI_FUZZ_CORPUS_DIR:?GO_CI_FUZZ_CORPUS_DIR is required} files
  files=$(find "${dir}" -type f 2>/dev/null | LC_ALL=C sort || true)
  if [[ -z ${files} ]]; then
    echo empty
    return 0
  fi
  local -a sum=(sha256sum)
  command -v sha256sum >/dev/null 2>&1 || sum=(shasum -a 256)
  (cd "${dir}" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 "${sum[@]}") | "${sum[@]}" | cut -c1-16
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
  if [[ -n ${GO_CI_VULN_COMMAND:-} ]]; then
    bash -c "${GO_CI_VULN_COMMAND}"
    return
  fi
  local -a args
  mapfile -t args < <(split "${GO_CI_GOVULNCHECK_ARGS:-}")
  go run "golang.org/x/vuln/cmd/govulncheck@${GO_CI_GOVULNCHECK_VERSION:?}" "${args[@]+"${args[@]}"}" ./...
}

# postgres_setup runs the postgres-setup-command, if any, against the ready container. The psql
# variables and the container's own POSTGRES_* variables point at it, then the stage env (test-env or
# integration-env) is exported on top, so the command sees the same variables the tests will.
postgres_setup() {
  [[ -n ${GO_CI_POSTGRES_SETUP:-} ]] || return 0
  export POSTGRES_USER=$1 POSTGRES_PASSWORD=$2 POSTGRES_DB=$3
  export PGHOST=127.0.0.1 PGPORT=5432 PGUSER=$1 PGPASSWORD=$2 PGDATABASE=$3
  export_env "${GO_CI_STAGE_ENV:-}"
  bash -euo pipefail -c "${GO_CI_POSTGRES_SETUP}"
}

# stage_postgres starts a postgres container on localhost:5432, waits until it accepts connections and
# then runs the optional setup command.
# The container is left running: the job's runner is discarded when the job ends.
stage_postgres() {
  : "${GO_CI_POSTGRES_IMAGE:?postgres-image is empty}"
  local user=${GO_CI_POSTGRES_USER:-postgres} password=${GO_CI_POSTGRES_PASSWORD:-postgres} db=${GO_CI_POSTGRES_DB:-postgres}
  docker run -d --name go-ci-postgres -p 5432:5432 \
    -e "POSTGRES_USER=${user}" -e "POSTGRES_PASSWORD=${password}" -e "POSTGRES_DB=${db}" \
    "${GO_CI_POSTGRES_IMAGE}" >/dev/null
  local i
  for ((i = 0; i < 60; i++)); do
    if docker exec go-ci-postgres pg_isready -h 127.0.0.1 -U "${user}" -d "${db}" >/dev/null 2>&1; then
      echo "postgres is ready"
      postgres_setup "${user}" "${password}" "${db}"
      return
    fi
    sleep 1
  done
  docker logs go-ci-postgres >&2 || true
  die 'postgres did not become ready within 60s'
}

main() {
  if [[ $# -ne 1 ]]; then
    usage
    return 1
  fi
  case $1 in
    test | fuzz | integration | e2e | vuln | postgres) "stage_$1" ;;
    corpus-digest) stage_corpus_digest ;;
    *)
      usage
      return 1
      ;;
  esac
}

main "$@"

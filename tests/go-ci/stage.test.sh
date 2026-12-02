#!/usr/bin/env bash
# Runs every go-ci stage against the passing and the failing fixture: a failing stage must fail.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
readonly STAGE="${HERE}/../../scripts/go-ci-stage.sh"
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"

# stage <fixture> <stage>  runs the stage inside the fixture with the inputs from the environment.
stage() {
  (cd "${HERE}/$1" && "${STAGE}" "$2")
}

GOOD=fixture
BAD=fixture-failing
export GO_CI_FUZZ_TIME=2s
export GO_CI_INTEGRATION_TAGS=integration
export GO_CI_E2E=./e2e.sh
export GO_CI_GOVULNCHECK_VERSION=v1.10.0

assert_status 'test passes on the good fixture' 0 stage "${GOOD}" test
assert_status 'test fails on the failing fixture' 1 stage "${BAD}" test
assert_status 'test without race and coverage passes' 0 env GO_CI_RACE=false GO_CI_COVERAGE=false bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'coverage-min above actual fails' 1 env GO_CI_COVERAGE_MIN=101 bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_contains 'coverage-min failure says why' "${OUT}" 'below coverage-min'
assert_status 'coverage-min below actual passes' 0 env GO_CI_COVERAGE_MIN=1 bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'test-flags are passed through' 0 env GO_CI_TEST_FLAGS='-run TestAdd -count=1' GO_CI_TEST_TIMEOUT=2m bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"

assert_status 'coverage-package-min met passes' 0 env GO_CI_COVERAGE_PACKAGE_MIN='.=40' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_contains 'coverage-package-min reports the package' "${OUT}" 'coverage .: 50.0% (minimum 40%)'
assert_status 'coverage-package-min not met fails' 1 env GO_CI_COVERAGE_PACKAGE_MIN='.=60' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_contains 'coverage-package-min failure names the package' "${OUT}" 'coverage .: 50.0% is below 60%'
assert_status 'coverage-package-min rule matching no package fails' 1 env GO_CI_COVERAGE_PACKAGE_MIN='nope=1' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'coverage-package-min needs coverage' 1 env GO_CI_COVERAGE=false GO_CI_COVERAGE_PACKAGE_MIN='.=1' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'test-env reaches go test' 0 env GO_CI_STAGE_ENV=$'FIXTURE_CHECK_ENV=1\nFIXTURE_ENV=set' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"
assert_status 'a test that needs the env fails without it' 1 env GO_CI_STAGE_ENV='FIXTURE_CHECK_ENV=1' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' test"

assert_status 'fuzz passes on the good fixture' 0 stage "${GOOD}" fuzz
assert_contains 'fuzz names the target' "${OUT}" 'fuzzed 1 target(s)'
assert_status 'fuzz fails on the failing fixture' 1 stage "${BAD}" fuzz

assert_status 'integration by tags passes' 0 stage "${GOOD}" integration
assert_status 'integration by tags fails on the failing fixture' 1 stage "${BAD}" integration
assert_status 'integration command passes' 0 env GO_CI_INTEGRATION=true bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' integration"
assert_status 'integration with nothing configured fails' 1 env GO_CI_INTEGRATION_TAGS= bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' integration"

assert_status 'e2e passes on the good fixture' 0 stage "${GOOD}" e2e
assert_status 'e2e fails on the failing fixture' 1 stage "${BAD}" e2e
assert_status 'e2e env reaches the command' 0 env GO_CI_STAGE_ENV=E2E_EXPECT=4 GO_CI_E2E_SETUP=true bash -c "cd '${HERE}/${BAD}' && GO_CI_E2E='[[ \${E2E_EXPECT} == 4 ]]' '${STAGE}' e2e"
assert_status 'a malformed env line fails' 1 env GO_CI_STAGE_ENV=NOEQUALS bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' e2e"

FAKE_BIN=$(mktemp -d)
cat >"${FAKE_BIN}/docker" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${FAKE_DOCKER_LOG}"
[[ ${FAKE_DOCKER_READY:-yes} == yes || $1 != exec ]]
FAKE
chmod +x "${FAKE_BIN}/docker"
export FAKE_DOCKER_LOG="${FAKE_BIN}/log"
: >"${FAKE_DOCKER_LOG}"
assert_status 'postgres starts the container and waits for it' 0 env PATH="${FAKE_BIN}:${PATH}" GO_CI_POSTGRES_IMAGE=postgres:17-alpine GO_CI_POSTGRES_USER=u GO_CI_POSTGRES_PASSWORD=p GO_CI_POSTGRES_DB=d "${STAGE}" postgres
assert_contains 'postgres publishes 5432 with the image' "$(cat "${FAKE_DOCKER_LOG}")" 'run -d --name go-ci-postgres -p 5432:5432 -e POSTGRES_USER=u -e POSTGRES_PASSWORD=p -e POSTGRES_DB=d postgres:17-alpine'
assert_contains 'postgres readiness is checked over TCP' "$(cat "${FAKE_DOCKER_LOG}")" 'pg_isready -h 127.0.0.1 -U u -d d'
assert_status 'postgres without an image fails' 1 env -u GO_CI_POSTGRES_IMAGE PATH="${FAKE_BIN}:${PATH}" "${STAGE}" postgres
FAKE_ENV_OUT="${FAKE_BIN}/env.out"
assert_status 'postgres-setup-command runs after the container is ready' 0 env PATH="${FAKE_BIN}:${PATH}" GO_CI_POSTGRES_IMAGE=postgres:17-alpine GO_CI_POSTGRES_USER=u GO_CI_POSTGRES_PASSWORD=p GO_CI_POSTGRES_DB=d GO_CI_STAGE_ENV=$'APP_PASSWORD=secret' GO_CI_POSTGRES_SETUP="echo \"\${PGHOST}:\${PGPORT} \${PGUSER}/\${PGPASSWORD}/\${PGDATABASE} \${POSTGRES_USER}/\${POSTGRES_DB} \${APP_PASSWORD}\" > '${FAKE_ENV_OUT}'" "${STAGE}" postgres
assert_eq 'the setup command sees the libpq, POSTGRES_ and stage env variables' '127.0.0.1:5432 u/p/d u/d secret' "$(cat "${FAKE_ENV_OUT}")"
assert_status 'a failing postgres-setup-command fails the stage' 1 env PATH="${FAKE_BIN}:${PATH}" GO_CI_POSTGRES_IMAGE=postgres:17-alpine GO_CI_POSTGRES_SETUP='false' "${STAGE}" postgres
: >"${FAKE_ENV_OUT}"
assert_status 'without a setup command nothing extra runs' 0 env PATH="${FAKE_BIN}:${PATH}" GO_CI_POSTGRES_IMAGE=postgres:17-alpine "${STAGE}" postgres
assert_eq 'and no env file was written' '' "$(cat "${FAKE_ENV_OUT}")"
rm -rf "${FAKE_BIN}"

assert_status 'vuln-command replaces govulncheck and passes' 0 env GO_CI_VULN_COMMAND='echo checked' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' vuln"
assert_contains 'vuln-command output is shown' "${OUT}" 'checked'
assert_status 'a failing vuln-command fails the stage with its own exit code' 3 env GO_CI_VULN_COMMAND='exit 3' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' vuln"
assert_status 'vuln-command runs in the module directory' 0 env GO_CI_VULN_COMMAND='test -f go.mod' bash -c "cd '${HERE}/${GOOD}' && '${STAGE}' vuln"

CORPUS=$(mktemp -d)
digest() { env GO_CI_FUZZ_CORPUS_DIR="$1" "${STAGE}" corpus-digest; }
assert_status 'a missing corpus has the digest empty' 0 digest "${CORPUS}/none"
assert_eq 'which is empty' empty "${OUT}"
assert_status 'an empty corpus directory is empty too' 0 digest "${CORPUS}"
assert_eq 'also empty' empty "${OUT}"
mkdir -p "${CORPUS}/FuzzA"
echo seed1 >"${CORPUS}/FuzzA/one"
assert_status 'a corpus has a digest' 0 digest "${CORPUS}"
first=${OUT}
assert_eq 'a corpus has a 16 character digest' 16 "${#first}"
assert_status 'it is computed again' 0 digest "${CORPUS}"
assert_eq 'the digest is stable' "${first}" "${OUT}"
echo seed2 >"${CORPUS}/FuzzA/two"
assert_status 'the corpus grew' 0 digest "${CORPUS}"
assert_eq 'a new corpus entry changes the digest, so the cache is saved' yes "$([[ ${OUT} != "${first}" ]] && echo yes || echo no)"
rm -rf "${CORPUS}"

assert_status 'unknown stage is rejected' 1 "${STAGE}" nonsense

echo "pretty test output"
SUMMARY_FILE=$(mktemp)
trap 'rm -f "${SUMMARY_FILE}"' EXIT
rm -rf "${HERE}/${GOOD}/.go-ci-reports" "${HERE}/${BAD}/.go-ci-reports"
assert_status 'test writes the JSON and JUnit reports' 0 stage "${GOOD}" test
assert_eq 'test.json exists' yes "$([[ -s ${HERE}/${GOOD}/.go-ci-reports/test.json ]] && echo yes || echo no)"
assert_eq 'junit.xml exists' yes "$([[ -s ${HERE}/${GOOD}/.go-ci-reports/junit.xml ]] && echo yes || echo no)"
assert_status 'the default format groups output for the Actions log' 1 stage "${BAD}" test
# On a CI runner gotestsum adds ANSI colors, so compare the text with them stripped.
# shellcheck disable=SC2001 # a regex over ANSI escape sequences cannot be written as ${var//pattern/}
plain_out() { sed $'s/\x1b\\[[0-9;]*m//g' <<<"${OUT}"; }
assert_contains 'failures are grouped' "$(plain_out)" '::group::FAIL TestAdd'
assert_contains 'failures become inline annotations' "${OUT}" '::error file='
assert_contains 'the annotation names the failing test' "${OUT}" 'title=Test failure%3A TestAdd'
GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" GO_CI_MODULE_DIR=tests/go-ci/fixture-failing assert_status 'a failing run still fails the stage' 1 stage "${BAD}" test
assert_contains 'the job summary says failed' "$(cat "${SUMMARY_FILE}")" '## Go tests: ❌ failed'
assert_contains 'the summary shows the failing line' "$(cat "${SUMMARY_FILE}")" 'add_test.go:8'
assert_contains 'annotations use repo-relative paths' "${OUT}" 'file=tests/go-ci/fixture-failing/add_test.go'
: >"${SUMMARY_FILE}"
GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" assert_status 'a passing run summarises as passed' 0 stage "${GOOD}" test
assert_contains 'the summary says passed' "$(cat "${SUMMARY_FILE}")" '✅ passed'
GO_CI_TEST_SUMMARY=false GO_CI_TEST_ANNOTATIONS=false GITHUB_STEP_SUMMARY="${SUMMARY_FILE}" assert_status 'summary and annotations can be turned off' 1 stage "${BAD}" test
assert_eq 'no annotation when annotations are off' no "$([[ ${OUT} == *'::error file='* ]] && echo yes || echo no)"
GO_CI_TEST_FORMAT=testdox assert_status 'testdox format passes' 0 stage "${GOOD}" test
assert_contains 'testdox prints readable names' "$(plain_out)" '✓ Add'
GO_CI_TEST_FORMAT=plain assert_status 'plain keeps the old go test output' 0 stage "${GOOD}" test
assert_eq 'plain writes no JSON report' no "$([[ ${OUT} == *'::group::'* ]] && echo yes || echo no)"
GO_CI_TEST_FORMAT=sparkles assert_status 'an unknown format is rejected' 1 stage "${GOOD}" test
assert_contains 'the error lists the valid formats' "${OUT}" 'github-actions'
rm -rf "${HERE}/${GOOD}/.go-ci-reports" "${HERE}/${BAD}/.go-ci-reports"
finish

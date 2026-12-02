#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SCRIPT="${HERE}/../../scripts/ci-changes.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

printf 'one\ttests/one/*\nshared\tMakefile\n' >"${WORK}/areas.tsv"
export AREAS_FILE="${WORK}/areas.tsv"
git init -q -b main "${WORK}/repo"
cd "${WORK}/repo"
git config user.name test && git config user.email test@example.com
mkdir -p tests/one other
touch tests/one/a other/a Makefile
git add -A && git commit -q -m base
BASE=$(git rev-parse HEAD)
echo x >>other/a && git commit -qam other && OTHER=$(git rev-parse HEAD)
echo x >>tests/one/a && git commit -qam one && ONE=$(git rev-parse HEAD)

event() { # json -> path of an event payload
  echo "$1" >"${WORK}/event.json"
  echo "${WORK}/event.json"
}
detect() { # event name, payload, sha
  OUT=$(GITHUB_EVENT_NAME=$1 GITHUB_EVENT_PATH=$(event "$2") GITHUB_SHA=$3 "${SCRIPT}" 2>&1) || return $?
}

detect pull_request "{\"pull_request\":{\"base\":{\"sha\":\"${BASE}\"},\"head\":{\"sha\":\"${OTHER}\"}}}" "${OTHER}"
assert_contains "a pull request reads its base and head: nothing in an area" "${OUT}" 'areas={"one":false,"shared":false}'
detect pull_request "{\"pull_request\":{\"base\":{\"sha\":\"${BASE}\"},\"head\":{\"sha\":\"${ONE}\"}}}" "${ONE}"
assert_contains "a pull request touching an area turns it on" "${OUT}" 'areas={"one":true,"shared":false}'
detect push "{\"before\":\"${BASE}\"}" "${ONE}"
assert_contains "a push runs everything" "${OUT}" 'areas={"one":true,"shared":true}'
detect push '{"before":"0000000000000000000000000000000000000000"}' "${ONE}"
assert_contains "a push to a new branch runs everything" "${OUT}" 'areas={"one":true,"shared":true}'
assert_status "outside GitHub the event name is required" 1 env -u GITHUB_EVENT_NAME "${SCRIPT}"
finish

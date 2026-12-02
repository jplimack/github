#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly CHANGES="${HERE}/../../scripts/changes.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

printf 'one\t.github/workflows/one.yaml\none\ttests/one/*\ntwo\tdocs/two.md\nshared\tMakefile\nshared\tscripts/*\n' >"${WORK}/areas.tsv"
export AREAS_FILE="${WORK}/areas.tsv"
git init -q -b main "${WORK}/repo"
cd "${WORK}/repo"
git config user.name test && git config user.email test@example.com
mkdir -p .github/workflows tests/one tests/other docs scripts
touch .github/workflows/one.yaml tests/one/a tests/other/a docs/two.md docs/other.md Makefile scripts/s.sh
git add -A && git commit -q -m base
BASE=$(git rev-parse HEAD)

change() { # file...  -> head sha of a commit touching the files
  local f
  for f in "$@"; do echo "x$RANDOM" >>"${f}"; done
  git add -A && git commit -q -m change && git rev-parse HEAD
}
# run leaves the per-area lines in OUT and the areas= JSON line in AREAS.
run() {
  local all
  all=$("${CHANGES}" "$@" 2>&1) || return $?
  OUT=$(grep -v '^areas=' <<<"${all}")
  AREAS=$(grep '^areas=' <<<"${all}")
}

head=$(change tests/one/a)
run "${BASE}" "${head}"
assert_eq "a file in an area turns only that area on" $'one=true\ntwo=false\nshared=false' "${OUT}"

head=$(change docs/other.md)
run "${BASE}" "${head}"
assert_eq "a file matching no area changes nothing extra" $'one=true\ntwo=false\nshared=false' "${OUT}"
run "$(git rev-parse HEAD~1)" "${head}"
assert_eq "an unmapped file alone turns nothing on" $'one=false\ntwo=false\nshared=false' "${OUT}"

head=$(change docs/two.md)
run "$(git rev-parse HEAD~1)" "${head}"
assert_eq "an exact path matches its own area" $'one=false\ntwo=true\nshared=false' "${OUT}"

head=$(change scripts/s.sh)
run "$(git rev-parse HEAD~1)" "${head}"
assert_eq "a shared change turns every area on" $'one=true\ntwo=true\nshared=true' "${OUT}"

run "" "${head}"
assert_eq "an empty base runs everything" $'one=true\ntwo=true\nshared=true' "${OUT}"
run "0000000000000000000000000000000000000000" "${head}"
assert_eq "a zero base (new branch) runs everything" $'one=true\ntwo=true\nshared=true' "${OUT}"
run "${BASE}" "${head}" --all
assert_eq "--all runs everything" $'one=true\ntwo=true\nshared=true' "${OUT}"
run "${BASE}" "${head}"
assert_eq "areas is one JSON object of every area" 'areas={"one":true,"two":true,"shared":true}' "${AREAS}"
head=$(change tests/one/a)
run "$(git rev-parse HEAD~1)" "${head}"
assert_eq "areas carries false as a JSON boolean" 'areas={"one":true,"two":false,"shared":false}' "${AREAS}"
assert_status "one argument is a usage error" 1 "${CHANGES}" "${head}"
finish

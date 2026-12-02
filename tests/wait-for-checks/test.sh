#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly EVAL="${HERE}/../../scripts/evaluate-checks.sh"

# node <name> <status> <conclusion|null> <id> <run>   one CheckRun node
node() {
  local conclusion=null
  [[ $3 == null ]] || conclusion="\"$3\""
  printf '{"__typename":"CheckRun","name":"%s","status":"%s","conclusion":%s,"databaseId":%s,"checkSuite":{"workflowRun":{"databaseId":%s}}}' "$1" "$2" "${conclusion}" "$4" "$5"
}
status_node() { # <context> <state>
  printf '{"__typename":"StatusContext","context":"%s","state":"%s"}' "$1" "$2"
}
arr() { local IFS=,; printf '[%s]' "$*"; }
# verdict <args...>  runs the evaluator on $INPUT and prints one field
result() { jq -r '.result' <<<"$(printf '%s' "${INPUT}" | "${EVAL}" "$@")"; }
field() { local f=$1; shift; jq -c "${f}" <<<"$(printf '%s' "${INPUT}" | "${EVAL}" "$@")"; }

INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)" "$(node b COMPLETED SUCCESS 2 5)")
assert_eq "all success" success "$(result)"
INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)" "$(node b IN_PROGRESS null 2 5)")
assert_eq "one in progress is pending" pending "$(result)"
assert_eq "names the pending check" '["b"]' "$(field .pending)"
INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)" "$(node b COMPLETED FAILURE 2 5)" "$(node c IN_PROGRESS null 3 5)")
assert_eq "a failure wins over pending" failure "$(result)"
assert_eq "names the failed check" '["b"]' "$(field .failed)"
for c in CANCELLED TIMED_OUT ACTION_REQUIRED STALE STARTUP_FAILURE; do
  INPUT=$(arr "$(node a COMPLETED "${c}" 1 5)")
  assert_eq "${c} is a failure" failure "$(result)"
done
INPUT=$(arr "$(node a COMPLETED SKIPPED 1 5)" "$(node b COMPLETED NEUTRAL 2 5)")
assert_eq "skipped and neutral are ok" success "$(result)"
INPUT=$(arr "$(node a COMPLETED FAILURE 1 5)" "$(node b COMPLETED SUCCESS 2 5)")
assert_eq "an excluded failure is ignored" success "$(result --exclude a)"
INPUT=$(arr "$(node a COMPLETED FAILURE 1 5)" "$(node b COMPLETED SUCCESS 2 5)")
assert_eq "include ignores checks that do not match" success "$(result --include b)"
assert_eq "include with a failing match fails" failure "$(result --include a)"
INPUT=$(arr "$(node 'Test x / one' COMPLETED SUCCESS 1 5)" "$(node 'Test x / two' COMPLETED FAILURE 2 5)" "$(node other IN_PROGRESS null 3 5)")
assert_eq "include takes a glob" success "$(result --include 'Test x / one')"
assert_eq "exclude is applied after include" success "$(result --include 'Test x*' --exclude 'Test x / two')"
assert_eq "an include that matches nothing is pending, not a pass, with min-checks" pending "$(result --include 'nothing*' --min-checks 1)"
INPUT=$(arr "$(node 'Test x / one' COMPLETED FAILURE 1 5)" "$(node 'Test x / two' COMPLETED FAILURE 2 5)" "$(node ok COMPLETED SUCCESS 3 5)")
assert_eq "a glob excludes several checks" success "$(result --exclude 'Test x*')"
INPUT=$(arr "$(node 'a.b' COMPLETED FAILURE 1 5)" "$(node ok COMPLETED SUCCESS 2 5)")
assert_eq "a dot in a glob is literal" failure "$(result --exclude 'aXb')"
assert_eq "a literal name still excludes" success "$(result --exclude 'a.b')"
INPUT=$(arr "$(node a COMPLETED FAILURE 1 5)" "$(node a COMPLETED SUCCESS 9 5)")
assert_eq "a later re-run supersedes a failure" success "$(result)"
INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)" "$(node a COMPLETED FAILURE 9 5)")
assert_eq "a later failing re-run counts" failure "$(result)"
INPUT=$(arr "$(node mine COMPLETED FAILURE 1 7)" "$(node other COMPLETED SUCCESS 2 5)")
assert_eq "the own run is excluded" success "$(result --own-run 7)"
assert_eq "without --own-run it counts" failure "$(result)"
INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)")
assert_eq "an expected workflow that has not appeared is pending" pending "$(result --expect 'deploy*')"
assert_eq "the missing glob is reported" '["^deploy.*$"]' "$(field .missing --expect 'deploy*')"
assert_eq "an expected workflow that appeared is satisfied" success "$(result --expect 'a')"
INPUT='[]'
assert_eq "no checks yet is pending" pending "$(result)"
assert_eq "no checks is fine when min-checks is 0" success "$(result --min-checks 0)"
INPUT=$(arr "$(node a COMPLETED SUCCESS 1 5)")
assert_eq "fewer than min-checks is pending" pending "$(result --min-checks 2)"
INPUT=$(arr "$(status_node ci/legacy SUCCESS)" "$(status_node ci/other PENDING)")
assert_eq "a pending commit status is pending" pending "$(result)"
INPUT=$(arr "$(status_node ci/legacy ERROR)")
assert_eq "an errored commit status is a failure" failure "$(result)"
INPUT=$(arr "$(status_node ci/legacy SUCCESS)")
assert_eq "a successful commit status is ok" success "$(result)"
assert_status "a non-numeric --own-run is rejected" 2 bash -c "echo '[]' | '${EVAL}' --own-run x"
assert_status "an unknown flag is a usage error" 2 bash -c "echo '[]' | '${EVAL}' --nope"
finish

#!/usr/bin/env bash
# Static checks of the rules the Scorecard API applies before it accepts published results
# (docs/scorecard.md). A violation here means publishing would be rejected.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WF="${HERE}/../../.github/workflows/scorecard.yaml"
readonly SCORECARD=ossf/scorecard-action
readonly ALLOWED='actions/checkout actions/upload-artifact github/codeql-action/upload-sarif ossf/scorecard-action step-security/harden-runner'
readonly RUNNER_RE='^ubuntu-(latest|[0-9]{2}\.[0-9]{2})(-arm)?$'

q() { yq -r "$1" "${WF}"; }

# The job that runs the action is the only one the API inspects, so there must be exactly one.
JOB=$(q '.jobs | to_entries | map(select(.value.steps[].uses | test("^'"${SCORECARD}"'@"))) | .[].key')
readonly JOB
assert_eq "exactly one scorecard job" "1" "$(printf '%s\n' "${JOB}" | grep -c .)"

assert_eq "no top-level env" "null" "$(q '.env')"
assert_eq "no top-level defaults" "null" "$(q '.defaults')"
assert_eq "no top-level write permission" "0" "$(q '[.permissions[] | select(. == "write")] | length')"
assert_eq "the job has no env" "null" "$(q ".jobs.${JOB}.env")"
assert_eq "the job has no defaults" "null" "$(q ".jobs.${JOB}.defaults")"
assert_eq "the job has no container" "null" "$(q ".jobs.${JOB}.container")"
assert_eq "the job has no services" "null" "$(q ".jobs.${JOB}.services")"
assert_eq "the job holds id-token: write" "write" "$(q ".jobs.${JOB}.permissions.id-token")"

RUNNER=$(q ".jobs.${JOB}.runs-on")
if [[ ${RUNNER} =~ ${RUNNER_RE} ]]; then ok "the runner is a literal GitHub-hosted Ubuntu label"; else bad "the runner '${RUNNER}' is not a literal Ubuntu label"; fi

assert_eq "no run steps" "0" "$(q ".jobs.${JOB}.steps | map(select(has(\"run\"))) | length")"
while IFS= read -r uses; do
  name=${uses%%@*}
  if [[ " ${ALLOWED} " == *" ${name} "* ]]; then ok "${name} is an allowed action"; else bad "${name} is not an allowed action"; fi
  if [[ ${uses} =~ @[0-9a-f]{40}$ ]]; then ok "${name} is pinned to a commit"; else bad "${name} is not pinned to a commit"; fi
done < <(q ".jobs.${JOB}.steps[].uses")

finish

#!/usr/bin/env bash
# Static checks of dependency-review.yaml: the documented inputs, least privilege and the action pin.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WF="${HERE}/../../.github/workflows/dependency-review.yaml"

q() { yq -r "$1" "${WF}"; }

assert_eq "fail-on-severity defaults to high" "high" "$(q '.on.workflow_call.inputs."fail-on-severity".default')"
assert_eq "runs-on defaults to ubuntu-latest" "ubuntu-latest" "$(q '.on.workflow_call.inputs."runs-on".default')"
assert_eq "the workflow holds only read at the top" "null" "$(q '.permissions."pull-requests"')"
assert_eq "the job may comment on the pull request" "write" "$(q '.jobs.review.permissions."pull-requests"')"
# shellcheck disable=SC2016 # a literal GitHub expression, not a shell expansion
assert_eq "the severity input reaches the action" '${{ inputs.fail-on-severity }}' "$(q '.jobs.review.steps[] | select(.uses | test("^actions/dependency-review-action@")) | .with."fail-on-severity"')"
assert_eq "no run steps" "0" "$(q '.jobs.review.steps | map(select(has("run"))) | length')"
while IFS= read -r uses; do
  if [[ ${uses} =~ @[0-9a-f]{40}$ ]]; then ok "${uses%%@*} is pinned to a commit"; else bad "${uses} is not pinned to a commit"; fi
done < <(q '.jobs.review.steps[].uses')
finish

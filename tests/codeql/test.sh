#!/usr/bin/env bash
# Static checks of codeql.yaml: the write permission stays on the one job, and the matrix and pins are as documented.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WF="${HERE}/../../.github/workflows/codeql.yaml"

q() { yq -r "$1" "${WF}"; }

assert_eq "the workflow holds only read at the top" "read" "$(q '.permissions.contents')"
assert_eq "no top-level security-events permission" "null" "$(q '.permissions."security-events"')"
assert_eq "the analyze job writes security events" "write" "$(q '.jobs.analyze.permissions."security-events"')"
assert_eq "languages is required" "true" "$(q '.on.workflow_call.inputs.languages.required')"
assert_eq "build-mode defaults to none" "none" "$(q '.on.workflow_call.inputs."build-mode".default')"
assert_eq "one matrix leg per language" "true" "$(q '.jobs.analyze.strategy.matrix.language | contains("needs.plan.outputs.languages")')"
assert_eq "the legs do not cancel each other" "false" "$(q '.jobs.analyze.strategy."fail-fast"')"
while IFS= read -r uses; do
  if [[ ${uses} =~ @[0-9a-f]{40}$ ]]; then ok "${uses%%@*} is pinned to a commit"; else bad "${uses} is not pinned to a commit"; fi
done < <(q '.jobs.analyze.steps[].uses | select(. != null)')
finish

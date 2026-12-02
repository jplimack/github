#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SCRIPTS="${HERE}/../../scripts"
readonly SHA=0123456789abcdef0123456789abcdef01234567
# shellcheck disable=SC2016 # a literal GitHub expression, not a shell expansion
readonly RUNS_ON_INPUT='${{ inputs.runs-on }}'
# shellcheck disable=SC2016 # a literal GitHub expression, not a shell expansion
readonly AREA_READ='fromJSON(needs.changes.outputs.areas).reuse'
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT
export REPO_ROOT="${WORK}"

# write_ci <area expression>  (ci.yaml that reads the area and calls both test workflows)
write_ci() {
  cat >"${WORK}/.github/workflows/ci.yaml" <<YAML
name: ci
on: pull_request
permissions:
  contents: read
jobs:
  t1:
    if: $1
    uses: ./.github/workflows/test-reuse.yaml
  t2:
    uses: ./.github/workflows/test-act.yaml
YAML
}

# split_ci: ci.yaml calls and reads the reuse test, a ci-shard.yaml calls the act test
split_ci() {
  write_ci "${AREA_READ}"
  sed -i.bak '/^  t2:/,$d' "${WORK}/.github/workflows/ci.yaml"
  printf 'name: shard\non: pull_request\npermissions:\n  contents: read\njobs:\n  t2:\n    uses: ./.github/workflows/test-act.yaml\n' >"${WORK}/.github/workflows/ci-shard.yaml"
  rm -f "${WORK}"/.github/workflows/*.bak
}

# write_reuse <permissions key> <runs-on value> <checkout ref suffix>
write_reuse() {
  cat >"${WORK}/.github/workflows/reuse.yaml" <<YAML
name: reuse
on:
  workflow_call:
    inputs:
      runs-on:
        type: string
        default: ubuntu-latest
$1:
  contents: read
jobs:
  j:
    runs-on: $2
    steps:
      - uses: actions/checkout$3
YAML
}

write_test_workflow() { # <name> <runner>
  cat >"${WORK}/.github/workflows/test-$1.yaml" <<YAML
name: test $1
on:
  workflow_call:
permissions:
  contents: read
jobs:
  j:
    runs-on: $2
    steps:
      - uses: actions/checkout@${SHA} # v7.0.1
YAML
}

write_readme() { printf '# index\n%s\n' "$1" >"${WORK}/README.md"; }

reset_repo() {
  find "${WORK}" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  mkdir -p "${WORK}/.github/workflows" "${WORK}/.github/actions/act" "${WORK}/tests/reuse" "${WORK}/tests/act" "${WORK}/docs" "${WORK}/ci"
  write_ci "${AREA_READ}"
  write_reuse permissions "${RUNS_ON_INPUT}" "@${SHA} # v7.0.1"
  write_test_workflow reuse ubicloud-standard-2
  write_test_workflow act ubicloud-standard-2
  printf 'name: act\nruns:\n  using: composite\n  steps: []\n' >"${WORK}/.github/actions/act/action.yml"
  printf 'reuse\t.github/workflows/reuse.yaml\nshared\tMakefile\n' >"${WORK}/ci/areas.tsv"
  write_readme '- [reuse](docs/reuse.md) [act](docs/act.md)'
  touch "${WORK}/docs/reuse.md" "${WORK}/docs/act.md"
}

reset_repo
echo "baseline"
assert_status "check-tests passes on a compliant repo" 0 "${SCRIPTS}/check-tests.sh"
assert_status "check-docs passes on a compliant repo" 0 "${SCRIPTS}/check-docs.sh"
assert_status "check-policy passes on a compliant repo" 0 "${SCRIPTS}/check-policy.sh"

echo "check-tests violations"
reset_repo && rmdir "${WORK}/tests/reuse"
assert_status "missing tests dir for a workflow fails" 1 "${SCRIPTS}/check-tests.sh"
assert_contains "names the workflow" "${OUT}" "reusable workflow 'reuse'"
reset_repo && rmdir "${WORK}/tests/act"
assert_status "missing tests dir for an action fails" 1 "${SCRIPTS}/check-tests.sh"
reset_repo && rm "${WORK}/.github/workflows/test-reuse.yaml"
assert_status "missing test workflow fails" 1 "${SCRIPTS}/check-tests.sh"
assert_contains "names the missing test workflow" "${OUT}" "has no .github/workflows/test-reuse.yaml"
reset_repo && printf 'name: ci\non: pull_request\npermissions:\n  contents: read\njobs: {}\n' >"${WORK}/.github/workflows/ci.yaml"
assert_status "test workflows not called by ci.yaml fail" 1 "${SCRIPTS}/check-tests.sh"
assert_contains "names the uncalled test workflow" "${OUT}" "calls ./.github/workflows/test-reuse.yaml"
reset_repo && write_ci "fromJSON(needs.changes.outputs.areas).other"
assert_status "area no job reads fails" 1 "${SCRIPTS}/check-tests.sh"
assert_contains "names the area" "${OUT}" "area 'reuse'"
reset_repo && split_ci
assert_status "tests wired into a shard workflow pass" 0 "${SCRIPTS}/check-tests.sh"

echo "check-workflow-budget violations"
reset_repo
assert_status "a small CI workflow is within budget" 0 "${SCRIPTS}/check-workflow-budget.sh"
assert_status "a CI workflow over the budget fails" 1 env WORKFLOW_BUDGET=1 "${SCRIPTS}/check-workflow-budget.sh"
assert_contains "names the workflow and its count" "${OUT}" "ci.yaml references 2 reusable workflows"

echo "check-docs violations"
reset_repo && rm "${WORK}/docs/act.md"
assert_status "missing docs page fails" 1 "${SCRIPTS}/check-docs.sh"
reset_repo && write_readme '- [reuse](docs/reuse.md)'
assert_status "missing README entry fails" 1 "${SCRIPTS}/check-docs.sh"
assert_contains "names the missing entry" "${OUT}" "does not index docs/act.md"
reset_repo
assert_status "test workflows need no docs page" 0 "${SCRIPTS}/check-docs.sh"

echo "check-policy violations"
reset_repo && write_reuse xpermissions "${RUNS_ON_INPUT}" "@${SHA} # v7.0.1"
assert_status "missing top-level permissions fails" 1 "${SCRIPTS}/check-policy.sh"
reset_repo && write_reuse permissions "${RUNS_ON_INPUT}" "@v4"
assert_status "tag-pinned third-party action fails" 1 "${SCRIPTS}/check-policy.sh"
reset_repo && write_reuse permissions "${RUNS_ON_INPUT}" "@${SHA}"
assert_status "SHA pin without version comment fails" 1 "${SCRIPTS}/check-policy.sh"
reset_repo && write_reuse permissions ubuntu-latest "@${SHA} # v7.0.1"
assert_status "hardcoded runner in a reusable workflow fails" 1 "${SCRIPTS}/check-policy.sh"
assert_contains "names the runner" "${OUT}" "hardcodes runs-on: ubuntu-latest"
reset_repo && write_reuse permissions "\${{ matrix.runner || inputs.runs-on }}" "@${SHA} # v7.0.1"
assert_status "an expression that falls back to the runs-on input is allowed" 0 "${SCRIPTS}/check-policy.sh"
reset_repo && write_reuse permissions "\${{ matrix.runner || 'ubuntu-latest' }}" "@${SHA} # v7.0.1"
assert_status "an expression with a hardcoded fallback is refused" 1 "${SCRIPTS}/check-policy.sh"
reset_repo
assert_status "a test workflow may hardcode its runner" 0 "${SCRIPTS}/check-policy.sh"
finish

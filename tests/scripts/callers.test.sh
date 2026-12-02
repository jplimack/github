#!/usr/bin/env bash
# check-callers.sh fails on each way a caller can drift from a reusable workflow, and sync-callers.sh copies jobs.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly CHECK="${HERE}/../../scripts/check-callers.sh"
readonly SYNC="${HERE}/../../scripts/sync-callers.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT
export REPO_ROOT="${WORK}"

git init -q "${WORK}"
mkdir -p "${WORK}/.github/workflows" "${WORK}/tests/callers"
cat >"${WORK}/.github/workflows/lib.yaml" <<'YAML'
name: lib
on:
  workflow_call:
    inputs:
      name:
        type: string
        required: true
      flag:
        type: boolean
        default: false
    secrets:
      token:
        required: false
permissions:
  contents: read
jobs:
  j:
    runs-on: ubuntu-latest
    steps:
      - run: echo ok
YAML
caller() { # <with lines> -> tests/callers/x.yaml
  printf 'name: c\non: pull_request\npermissions: {}\njobs:\n  a:\n    uses: ./.github/workflows/lib.yaml\n    with:\n%s\n' "$1" >"${WORK}/tests/callers/x.yaml"
}

caller '      name: n'
assert_status 'a caller that matches passes' 0 "${CHECK}"
caller '      name: n
      flag: true'
assert_status 'a boolean input given a boolean passes' 0 "${CHECK}"
caller '      name: n
      renamed: x'
assert_status 'an input the workflow no longer has fails' 1 "${CHECK}"
assert_contains 'and is named' "${OUT}" 'input "renamed" is not defined'
caller '      flag: true'
assert_status 'a missing required input fails' 1 "${CHECK}"
caller '      name: true'
assert_status 'a boolean given to a string input fails' 1 "${CHECK}"
# shellcheck disable=SC2016 # a literal GitHub expression
caller '      name: ${{ needs.other.outputs.tag }}'
printf 'paths:\n  tests/callers/*.yaml:\n    ignore:\n      - '"'"'property "[^"]+" is not defined in object type \\{\\}'"'"'\n' >"${WORK}/tests/callers/.actionlint.yaml"
assert_status 'a reference to the caller repository'"'"'s other jobs is excused' 0 "${CHECK}"
rm "${WORK}/tests/callers/x.yaml"
assert_status 'no caller copies is an error, not a pass' 1 "${CHECK}"

echo "sync"
cat >"${WORK}/gh" <<'FAKE'
#!/usr/bin/env bash
# gh api repos/o/repo/contents/.github/workflows[/file] [--jq expr]
case $2 in
  */contents/.github/workflows) printf 'ci.yml\nnotes.txt\n' ;;
  */contents/.github/workflows/ci.yml)
    base64 <<'YAML'
name: CI
on: pull_request
jobs:
  go:
    needs: other
    if: github.event_name == 'push'
    uses: o/github/.github/workflows/lib.yaml@v2
    with:
      name: from-a-real-caller
  local:
    uses: ./.github/workflows/local.yaml
  steps-only:
    runs-on: ubuntu-latest
    steps:
      - run: echo
YAML
    ;;
esac
FAKE
chmod +x "${WORK}/gh"
assert_status 'sync copies only the jobs that call the reusable workflows' 0 env GH_BIN="${WORK}/gh" OWNER=o OUT_DIR="${WORK}/synced" "${SYNC}" real
assert_eq 'one job, prefixed with its file' '["ci-go"]' "$(yq -o=json -I0 '.jobs | keys' "${WORK}/synced/real.yaml")"
assert_eq 'it points at the local workflow' './.github/workflows/lib.yaml' "$(yq -r '.jobs.ci-go.uses' "${WORK}/synced/real.yaml")"
assert_eq 'it keeps the with block' 'from-a-real-caller' "$(yq -r '.jobs.ci-go.with.name' "${WORK}/synced/real.yaml")"
assert_eq 'it drops needs and if' 'false false' "$(yq -r '.jobs.ci-go | (has("needs") | tostring) + " " + (has("if") | tostring)' "${WORK}/synced/real.yaml")"
finish

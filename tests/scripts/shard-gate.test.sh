#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly GATE="${HERE}/../../scripts/shard-gate.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

mkdir -p "${WORK}/wf"
touch "${WORK}/wf/ci-go.yaml" "${WORK}/wf/ci-node.yaml" "${WORK}/wf/ci.yaml" "${WORK}/wf/test-x.yaml"

# A fake gh that prints the next file of $FAKE_RUNS (one per call, the last repeats) and counts calls.
cat >"${WORK}/gh" <<'FAKE'
#!/usr/bin/env bash
n=$(($(cat "${FAKE_COUNT}" 2>/dev/null || echo 0) + 1))
echo "${n}" >"${FAKE_COUNT}"
files=("${FAKE_RUNS}"/*.json)
((n <= ${#files[@]})) || n=${#files[@]}
cat "${files[$((n - 1))]}"
FAKE
chmod +x "${WORK}/gh"
export GH_BIN="${WORK}/gh" FAKE_RUNS="${WORK}/runs" FAKE_COUNT="${WORK}/count"
export REPO=o/r SHA=abc EVENT=pull_request WORKFLOWS_DIR="${WORK}/wf" MIN_INTERVAL=1 MAX_INTERVAL=1 TIMEOUT=2

run_json() { # file path:status:conclusion...
  local file=$1 spec out='' id=1
  shift
  for spec in "$@"; do
    IFS=: read -r p s c <<<"${spec}"
    out+="{\"id\":${id},\"path\":\".github/workflows/${p}.yaml\",\"status\":\"${s}\",\"conclusion\":$([[ -n ${c} ]] && echo "\"${c}\"" || echo null)},"
    id=$((id + 1))
  done
  echo "{\"workflow_runs\":[${out%,}]}" >"${FAKE_RUNS}/${file}.json"
}
reset() { rm -rf "${FAKE_RUNS}" "${FAKE_COUNT}"; mkdir -p "${FAKE_RUNS}"; }
gate() { "${GATE}"; }

reset; run_json 1 ci-go:completed:success ci-node:completed:success
assert_status "every shard green passes" 0 gate
assert_contains "counts the shards" "${OUT}" "every shard workflow succeeded (2)"

reset; run_json 1 ci-go:completed:success ci-node:completed:failure
assert_status "a failed shard fails" 1 gate
assert_contains "names the failed shard" "${OUT}" "ci-node.yaml failure"

reset; run_json 1 ci-go:completed:startup_failure ci-node:completed:success
assert_status "a shard GitHub refused to start fails at once" 1 gate
assert_contains "names the startup failure" "${OUT}" "ci-go.yaml startup_failure"

reset; run_json 1 ci-go:completed:cancelled ci-node:completed:success
assert_status "a cancelled shard fails" 1 gate

reset; run_json 1 ci-go:completed:success ci-node:completed:skipped
assert_status "a shard run that is itself skipped fails" 1 gate

reset; run_json 1 ci-go:completed:success
assert_status "a shard that never started times out and fails" 3 gate
assert_contains "names the missing shard" "${OUT}" "ci-node.yaml missing"

reset; run_json 1 ci-go:completed:success ci-node:in_progress:
assert_status "a shard that never finishes times out and fails" 3 gate
assert_contains "names the pending shard" "${OUT}" "ci-node.yaml pending"

reset; run_json 1 ci-go:completed:success ci-node:queued:; run_json 2 ci-go:completed:success ci-node:completed:success
assert_status "a pending shard that then succeeds passes" 0 gate

reset; echo '{"workflow_runs":[]}' >"${FAKE_RUNS}/1.json"
assert_status "no runs at all fails" 3 gate

reset
echo '{"workflow_runs":[{"id":5,"path":".github/workflows/ci-go.yaml","status":"completed","conclusion":"failure"},{"id":9,"path":".github/workflows/ci-go.yaml","status":"completed","conclusion":"success"},{"id":6,"path":".github/workflows/ci-node.yaml","status":"completed","conclusion":"success"}]}' >"${FAKE_RUNS}/1.json"
assert_status "the newest run of a shard decides" 0 gate

reset; run_json 1 ci-go:completed:success ci-node:completed:success other:completed:failure
assert_status "workflows that are not shards are ignored" 0 gate

rm -f "${WORK}/wf/ci-go.yaml" "${WORK}/wf/ci-node.yaml"
assert_status "no shard files is an error, not a pass" 1 gate

assert_contains 'a shard that never starts is waited for 15 minutes by default' "$(cat "${GATE}")" 'TIMEOUT:-900'

finish

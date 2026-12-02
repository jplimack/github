#!/usr/bin/env bash
# Pass when every CI shard workflow (.github/workflows/ci-*.yaml) has a successful run for this commit and
# event; fail on the first shard whose run did not succeed. Used by the ci-gate job of ci.yaml.
#
# The expected shards come from the checked-out files, so a new shard is covered without editing the gate.
# A shard with no run yet is pending, and still missing at TIMEOUT it fails the gate: a workflow file that
# GitHub refuses to start shows up as a run concluding startup_failure, which fails at once. A shard whose
# jobs were all skipped by change detection still succeeds, because each shard always runs its `changes` job.
#   env: REPO owner/name, SHA head commit of the run, EVENT pull_request|push, GH_TOKEN,
#        WORKFLOWS_DIR (.github/workflows), TIMEOUT seconds (2400), MIN_INTERVAL (15), MAX_INTERVAL (60), GH_BIN (gh)
set -euo pipefail

# shard_paths prints the workflow path of every shard, one per line.
shard_paths() {
  local dir=${WORKFLOWS_DIR:-.github/workflows} f
  for f in "${dir}"/ci-*.yaml; do
    [[ -e ${f} ]] && echo ".github/workflows/$(basename "${f}")"
  done
  return 0
}

# verdicts prints "<path> <state>" per shard from the workflow runs JSON on stdin, state being
# ok, pending, missing or the run's conclusion. A re-run keeps its run id, so the highest id is the latest.
verdicts() {
  local paths=$1
  jq -r --argjson paths "${paths}" '
    .workflow_runs as $runs
    | $paths[] as $p
    | ([$runs[] | select((.path | split("@")[0]) == $p)] | sort_by(.id) | last) as $r
    | "\($p) " + (if $r == null then "missing"
                  elif $r.status != "completed" then "pending"
                  elif $r.conclusion == "success" then "ok"
                  else ($r.conclusion // "unknown") end)'
}

main() {
  : "${REPO:?REPO is required}" "${SHA:?SHA is required}" "${EVENT:?EVENT is required}"
  local timeout=${TIMEOUT:-2400} interval=${MIN_INTERVAL:-15} max=${MAX_INTERVAL:-60}
  local start=$SECONDS paths runs lines bad waiting
  paths=$(shard_paths | jq -R . | jq -sc .)
  if [[ ${paths} == '[]' ]]; then
    echo "error: no shard workflows (ci-*.yaml) found, so there is nothing to wait for" >&2
    return 1
  fi

  while :; do
    runs=$("${GH_BIN:-gh}" api "repos/${REPO}/actions/runs?head_sha=${SHA}&event=${EVENT}&per_page=100")
    lines=$(verdicts "${paths}" <<<"${runs}")
    bad=$(awk '$2 != "ok" && $2 != "pending" && $2 != "missing"' <<<"${lines}")
    if [[ -n ${bad} ]]; then
      echo "error: shard workflows that did not succeed:" >&2
      echo "${bad}" >&2
      return 1
    fi
    waiting=$(awk '$2 != "ok"' <<<"${lines}")
    if [[ -z ${waiting} ]]; then
      echo "ok: every shard workflow succeeded ($(wc -l <<<"${lines}" | tr -d ' '))"
      return 0
    fi
    echo "waiting for: $(tr '\n' ';' <<<"${waiting}")" >&2
    if ((SECONDS - start >= timeout)); then
      echo "error: timed out after ${timeout}s; never finished or never started:" >&2
      echo "${waiting}" >&2
      return 3
    fi
    sleep "${interval}"
    interval=$((interval * 3 / 2))
    ((interval <= max)) || interval=${max}
  done
}

main "$@"

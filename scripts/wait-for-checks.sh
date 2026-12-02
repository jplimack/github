#!/usr/bin/env bash
# Wait until every check on a commit has completed successfully, or fail fast on the first failure.
# One GraphQL call per poll (more only when there are over 100 checks); the interval backs off from
# MIN_INTERVAL to MAX_INTERVAL seconds. Exit codes: 0 success, 1 a check failed, 3 timed out,
# 4 (evaluate mode) still pending.
#   env: REPO owner/name, SHA, GH_TOKEN, MODE poll|evaluate (poll), INCLUDE, EXCLUDE and EXPECT (globs, one per line),
#        TIMEOUT seconds (1800), SETTLE seconds of unbroken success before passing (20), MIN_CHECKS (1),
#        MIN_INTERVAL (10), MAX_INTERVAL (60), OWN_RUN run id to leave out (0), GH_BIN (gh), GITHUB_OUTPUT
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly EVALUATE="${SCRIPT_DIR}/evaluate-checks.sh"
# shellcheck disable=SC2016 # the $ signs are GraphQL variables, not shell expansions
readonly QUERY='query($owner:String!,$name:String!,$oid:GitObjectID!,$after:String){repository(owner:$owner,name:$name){object(oid:$oid){... on Commit{statusCheckRollup{contexts(first:100,after:$after){pageInfo{hasNextPage endCursor}nodes{__typename ... on CheckRun{name status conclusion databaseId checkSuite{workflowRun{databaseId}}} ... on StatusContext{context state}}}}}}}}'
API_CALLS=0
NODES_FILE=''

# fetch_nodes prints every context node of the commit as one JSON array.
fetch_nodes() {
  local owner=${REPO%%/*} name=${REPO#*/} cursor='' page nodes='[]' more
  while :; do
    local -a args=(api graphql -f "query=${QUERY}" -F "owner=${owner}" -F "name=${name}" -F "oid=${SHA}")
    [[ -z ${cursor} ]] || args+=(-F "after=${cursor}")
    page=$("${GH_BIN:-gh}" "${args[@]}")
    API_CALLS=$((API_CALLS + 1))
    nodes=$(jq -c --argjson more "$(jq -c '.data.repository.object.statusCheckRollup.contexts.nodes // []' <<<"${page}")" '. + $more' <<<"${nodes}")
    more=$(jq -r '.data.repository.object.statusCheckRollup.contexts.pageInfo.hasNextPage // false' <<<"${page}")
    [[ ${more} == true ]] || break
    cursor=$(jq -r '.data.repository.object.statusCheckRollup.contexts.pageInfo.endCursor' <<<"${page}")
  done
  printf '%s' "${nodes}"
}

# evaluate reads the nodes on stdin and applies the exclusion, expectation and own-run settings.
evaluate() {
  local -a args=(--own-run "${OWN_RUN:-0}" --min-checks "${MIN_CHECKS:-1}")
  local glob
  while IFS= read -r glob; do [[ -z ${glob} ]] || args+=(--include "${glob}"); done <<<"${INCLUDE:-}"
  while IFS= read -r glob; do [[ -z ${glob} ]] || args+=(--exclude "${glob}"); done <<<"${EXCLUDE:-}"
  while IFS= read -r glob; do [[ -z ${glob} ]] || args+=(--expect "${glob}"); done <<<"${EXPECT:-}"
  "${EVALUATE}" "${args[@]}"
}

emit() { # result failed waited
  {
    echo "result=$1"
    echo "failed=$2"
    echo "waited-seconds=$3"
    echo "api-calls=${API_CALLS}"
  } >>"${GITHUB_OUTPUT:-/dev/stdout}"
}

main() {
  : "${REPO:?REPO is required}" "${SHA:?SHA is required}"
  local mode=${MODE:-poll} timeout=${TIMEOUT:-1800} settle=${SETTLE:-20}
  local interval=${MIN_INTERVAL:-10} max=${MAX_INTERVAL:-60}
  local start=$SECONDS ok_since='' verdict result failed
  NODES_FILE=$(mktemp)
  trap 'rm -f "${NODES_FILE}"' EXIT

  while :; do
    fetch_nodes >"${NODES_FILE}"
    verdict=$(evaluate <"${NODES_FILE}")
    result=$(jq -r .result <<<"${verdict}")
    failed=$(jq -r '.failed | join(",")' <<<"${verdict}")
    echo "checks: ${result} ($(jq -r '.total' <<<"${verdict}") total, pending: $(jq -c '.pending' <<<"${verdict}"), failed: $(jq -c '.failed' <<<"${verdict}"), api calls: ${API_CALLS})" >&2

    if [[ ${mode} == evaluate ]]; then
      emit "${result}" "${failed}" $((SECONDS - start))
      case ${result} in success) return 0 ;; failure) return 1 ;; *) return 4 ;; esac
    fi

    case ${result} in
      failure)
        emit failure "${failed}" $((SECONDS - start))
        echo "error: failed checks: ${failed}" >&2
        return 1
        ;;
      success)
        [[ -n ${ok_since} ]] || ok_since=$SECONDS
        if ((SECONDS - ok_since >= settle)); then
          emit success '' $((SECONDS - start))
          return 0
        fi
        ;;
      *) ok_since='' ;;
    esac

    if ((SECONDS - start >= timeout)); then
      emit timeout "${failed}" $((SECONDS - start))
      echo "error: timed out after ${timeout}s waiting for checks" >&2
      return 3
    fi
    sleep "${interval}"
    interval=$((interval * 3 / 2))
    ((interval <= max)) || interval=${max}
    ((interval >= 1)) || interval=1
  done
}

main "$@"

#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WAIT="${HERE}/../../scripts/wait-for-checks.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake gh that prints the next page file from $TMP/pages in order and counts its calls.
mkdir -p "${TMP}/bin" "${TMP}/pages"
cat >"${TMP}/bin/gh" <<'FAKE'
#!/usr/bin/env bash
n=$(cat "${FAKE_DIR}/calls" 2>/dev/null || echo 0)
n=$((n + 1))
echo "${n}" >"${FAKE_DIR}/calls"
f="${FAKE_DIR}/pages/${n}.json"
[[ -f ${f} ]] || f=$(ls "${FAKE_DIR}"/pages/*.json | tail -1)
cat "${f}"
FAKE
chmod +x "${TMP}/bin/gh"
export FAKE_DIR=${TMP} GH_BIN="${TMP}/bin/gh" REPO=o/r SHA=abc GITHUB_OUTPUT="${TMP}/out"

# page <hasNext> <cursor> nodes...   one GraphQL response
page() {
  local has=$1 cursor=$2 nodes
  shift 2
  nodes=$(IFS=,; printf '%s' "$*")
  printf '{"data":{"repository":{"object":{"statusCheckRollup":{"contexts":{"pageInfo":{"hasNextPage":%s,"endCursor":"%s"},"nodes":[%s]}}}}}}' "${has}" "${cursor}" "${nodes}"
}
check() { printf '{"__typename":"CheckRun","name":"%s","status":"%s","conclusion":%s,"databaseId":%s,"checkSuite":{"workflowRun":{"databaseId":5}}}' "$1" "$2" "$3" "$4"; }
reset() { rm -f "${TMP}/calls" "${TMP}/out" "${TMP}"/pages/*.json; }
out() { grep "^$1=" "${TMP}/out" | tail -1 | cut -d= -f2-; }
run() { MIN_INTERVAL=1 MAX_INTERVAL=1 "$@"; }

reset
page false "" "$(check a COMPLETED '"SUCCESS"' 1)" >"${TMP}/pages/1.json"
SETTLE=0 assert_status "all green passes" 0 run "${WAIT}"
assert_eq "result output" success "$(out result)"
assert_eq "one API call for one page" 1 "$(out api-calls)"

reset
page false "" "$(check a COMPLETED '"SUCCESS"' 1)" "$(check b IN_PROGRESS null 2)" >"${TMP}/pages/1.json"
page false "" "$(check a COMPLETED '"SUCCESS"' 1)" "$(check b COMPLETED '"SUCCESS"' 2)" >"${TMP}/pages/2.json"
SETTLE=0 assert_status "waits through pending then passes" 0 run "${WAIT}"
assert_eq "two polls were needed" 2 "$(out api-calls)"

reset
page false "" "$(check a COMPLETED '"FAILURE"' 1)" "$(check b IN_PROGRESS null 2)" >"${TMP}/pages/1.json"
SETTLE=0 assert_status "fails fast without waiting for pending checks" 1 run "${WAIT}"
assert_eq "failed output" a "$(out failed)"
assert_eq "one call only" 1 "$(out api-calls)"

reset
page false "" "$(check a IN_PROGRESS null 1)" >"${TMP}/pages/1.json"
TIMEOUT=2 SETTLE=0 assert_status "times out" 3 run "${WAIT}"
assert_eq "timeout output" timeout "$(out result)"

reset
page true c1 "$(check a COMPLETED '"SUCCESS"' 1)" >"${TMP}/pages/1.json"
page false "" "$(check b COMPLETED '"SUCCESS"' 2)" >"${TMP}/pages/2.json"
SETTLE=0 assert_status "follows pagination" 0 run "${WAIT}"
assert_eq "two calls for two pages" 2 "$(out api-calls)"

reset
page false "" "$(check a COMPLETED '"FAILURE"' 1)" "$(check b COMPLETED '"SUCCESS"' 2)" >"${TMP}/pages/1.json"
EXCLUDE=a SETTLE=0 assert_status "an excluded failure is ignored" 0 run "${WAIT}"

reset
page false "" "$(check a COMPLETED '"FAILURE"' 1)" "$(check b COMPLETED '"SUCCESS"' 2)" >"${TMP}/pages/1.json"
INCLUDE=b SETTLE=0 assert_status "include waits only for the named check" 0 run "${WAIT}"

reset
page false "" "$(check a COMPLETED '"SUCCESS"' 1)" >"${TMP}/pages/1.json"
MODE=evaluate assert_status "evaluate mode passes on success without waiting" 0 run "${WAIT}"
reset
page false "" "$(check a IN_PROGRESS null 1)" >"${TMP}/pages/1.json"
MODE=evaluate assert_status "evaluate mode reports pending as 4" 4 run "${WAIT}"
reset
page false "" "$(check a COMPLETED '"FAILURE"' 1)" >"${TMP}/pages/1.json"
MODE=evaluate assert_status "evaluate mode reports failure as 1" 1 run "${WAIT}"

reset
page false "" >"${TMP}/pages/1.json"
TIMEOUT=2 SETTLE=0 assert_status "no checks at all never passes" 3 run "${WAIT}"
assert_status "missing REPO is an error" 1 env -u REPO "${WAIT}"
finish

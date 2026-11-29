#!/usr/bin/env bash
# Tests for scripts/apply-labels.sh with a stubbed gh that records every call.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
readonly APPLY="${HERE}/../../scripts/apply-labels.sh"

TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT
mkdir "${TMP}/bin"
export CALL_LOG="${TMP}/calls"

# The stub serves $GQL_JSON for the GraphQL read and logs every other call with its stdin.
cat >"${TMP}/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"${CALL_LOG}"
if [[ $2 == graphql ]]; then
  printf '%s\n' "${GQL_JSON}"
elif [[ $* == *"-X PUT"* ]]; then
  cat >>"${CALL_LOG}.put"
fi
STUB
chmod +x "${TMP}/bin/gh"
export PATH="${TMP}/bin:${PATH}"
export GITHUB_REPOSITORY=o/r PR_NUMBER=5 GITHUB_OUTPUT="${TMP}/out"
readonly MANAGED="size/ complexity/ area/ type/"

# response <pr labels, space free csv> <repo labels csv>
response() {
  jq -nc --arg pr "$1" --arg repo "$2" '
    def nodes($csv): {nodes: ($csv | split(",") | map(select(. != "") | {name: .}))};
    {data: {repository: {pullRequest: {labels: nodes($pr)}, labels: nodes($repo)}}}'
}
reset() { : >"${CALL_LOG}"; : >"${CALL_LOG}.put"; : >"${GITHUB_OUTPUT}"; }
write_desired() { printf '%s\n' "$@" >"${TMP}/desired"; }

reset
write_desired size/S complexity/low
GQL_JSON=$(response "size/S,complexity/low,bug" "size/S,complexity/low") assert_status "up to date succeeds" 0 "${APPLY}" --desired "${TMP}/desired" --managed "${MANAGED}"
assert_eq "an up-to-date PR costs one call" 1 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"
assert_contains "the call count is reported" "${OUT}" "api-calls=1"
assert_contains "the call count reaches GITHUB_OUTPUT" "$(cat "${GITHUB_OUTPUT}")" "api-calls=1"

reset
write_desired size/M complexity/low area/go
GQL_JSON=$(response "size/S,complexity/low,bug" "size/S,size/M,complexity/low,area/go") assert_status "changes with existing labels succeed" 0 "${APPLY}" --desired "${TMP}/desired" --managed "${MANAGED}"
assert_eq "one read and one write" 2 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"
assert_contains "the write is a PUT to the issue labels" "$(tail -n 1 "${CALL_LOG}")" "-X PUT repos/o/r/issues/5/labels"
final=$(jq -c '.labels | sort' "${CALL_LOG}.put")
assert_eq "managed labels swap and others stay" '["area/go","bug","complexity/low","size/M"]' "${final}"
assert_contains "two calls are reported" "${OUT}" "api-calls=2"

reset
write_desired size/XL area/new
GQL_JSON=$(response "" "size/S") assert_status "missing labels are created" 0 "${APPLY}" --desired "${TMP}/desired" --managed "${MANAGED}"
assert_eq "one read, two creates, one write" 4 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"
assert_contains "size/XL is created with its color" "$(cat "${CALL_LOG}")" "name=size/XL -f color=d1242f"
assert_contains "area/new is created with its color" "$(cat "${CALL_LOG}")" "name=area/new -f color=0969da"
assert_contains "four calls are reported" "${OUT}" "api-calls=4"

reset
write_desired size/S
GQL_JSON=$(response "size/M" "size/S,size/M") assert_status "dry run succeeds" 0 "${APPLY}" --desired "${TMP}/desired" --managed "${MANAGED}" --dry-run
assert_eq "a dry run only reads" 1 "$(wc -l <"${CALL_LOG}" | tr -d ' ')"
assert_contains "a dry run prints the changes" "${OUT}" "+size/S"

assert_status "missing --desired is a usage error" 1 "${APPLY}" --managed x
finish

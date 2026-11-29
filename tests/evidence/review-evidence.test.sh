#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly EVIDENCE="${HERE}/../../scripts/collect-review-evidence.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake gh: graphql returns $TMP/graphql.json, the rules endpoint returns $TMP/rules.json (or fails if absent).
cat >"${TMP}/gh" <<'FAKE'
#!/usr/bin/env bash
echo "$*" >>"${FAKE_DIR}/calls"
if [[ $* == *graphql* ]]; then cat "${FAKE_DIR}/graphql.json"; exit 0; fi
if [[ -f ${FAKE_DIR}/rules.json ]]; then cat "${FAKE_DIR}/rules.json"; exit 0; fi
exit 1
FAKE
chmod +x "${TMP}/gh"
export FAKE_DIR=${TMP} GH_BIN="${TMP}/gh"
# ev runs the script without its stderr, which carries the API call count.
ev() { "${EVIDENCE}" "$@" 2>/dev/null; }
field() { jq -c "$1" <<<"${OUT}"; }
reset() { rm -f "${TMP}/calls" "${TMP}/rules.json"; }

cat >"${TMP}/graphql.json" <<'JSON'
{"data":{"repository":{"object":{"associatedPullRequests":{"nodes":[{"number":7,"url":"https://x/pull/7","mergedAt":"2026-11-29T10:00:00Z","baseRefName":"main","mergedBy":{"login":"carol"},"reviews":{"nodes":[
 {"state":"APPROVED","submittedAt":"2026-11-29T08:00:00Z","author":{"login":"alice"}},
 {"state":"CHANGES_REQUESTED","submittedAt":"2026-11-29T07:00:00Z","author":{"login":"bob"}},
 {"state":"APPROVED","submittedAt":"2026-11-29T09:00:00Z","author":{"login":"bob"}},
 {"state":"APPROVED","submittedAt":"2026-11-29T06:00:00Z","author":{"login":"dave"}},
 {"state":"CHANGES_REQUESTED","submittedAt":"2026-11-29T09:30:00Z","author":{"login":"dave"}},
 {"state":"COMMENTED","submittedAt":"2026-11-29T05:00:00Z","author":null}]}}]},
 "statusCheckRollup":{"contexts":{"nodes":[{"__typename":"CheckRun","name":"ci-gate","status":"COMPLETED","conclusion":"SUCCESS"},{"__typename":"CheckRun","name":"lint","status":"COMPLETED","conclusion":"FAILURE"},{"__typename":"StatusContext","context":"legacy","state":"PENDING"}]}}}}}}
JSON
reset
printf '[{"type":"pull_request","parameters":{"required_approving_review_count":2}},{"type":"deletion"}]' >"${TMP}/rules.json"
assert_status "evidence for a merged PR" 0 ev --repo o/r --sha abc
assert_eq "pull request" '{"number":7,"url":"https://x/pull/7","baseRef":"main","mergedAt":"2026-11-29T10:00:00Z","mergedBy":"carol"}' "$(field .pullRequest)"
assert_eq "only the latest review of each author counts" '["alice","bob"]' "$(field '[.approvals[].login]')"
assert_eq "required approvals come from the branch rules" 2 "$(field .requiredApprovals)"
assert_eq "two approvals meet two required" true "$(field .approvalsMet)"
assert_eq "checks are normalised and sorted" '[{"name":"ci-gate","result":"success"},{"name":"legacy","result":"pending"},{"name":"lint","result":"failure"}]' "$(field .checks)"
assert_eq "two API calls were made" 2 "$(wc -l <"${TMP}/calls" | tr -d ' ')"

reset
printf '[{"type":"pull_request","parameters":{"required_approving_review_count":3}}]' >"${TMP}/rules.json"
assert_status "too few approvals" 0 ev --repo o/r --sha abc
assert_eq "two approvals do not meet three" false "$(field .approvalsMet)"

reset
printf '[{"type":"pull_request","parameters":{"required_approving_review_count":0}}]' >"${TMP}/rules.json"
assert_status "a branch that requires no approvals" 0 ev --repo o/r --sha abc
assert_eq "met trivially" true "$(field .approvalsMet)"
assert_contains "says so honestly" "$(field .note)" "requires no approvals"

reset
assert_status "no rules endpoint is tolerated" 0 ev --repo o/r --sha abc
assert_eq "unknown required approvals" null "$(field .requiredApprovals)"
assert_eq "unknown means not judged" null "$(field .approvalsMet)"

printf '{"data":{"repository":{"object":{"associatedPullRequests":{"nodes":[]},"statusCheckRollup":null}}}}' >"${TMP}/graphql.json"
reset
assert_status "a direct push has no pull request" 0 ev --repo o/r --sha abc
assert_eq "no pull request" null "$(field .pullRequest)"
assert_eq "no approvals are invented" '[]' "$(field .approvals)"
assert_contains "explains" "$(field .note)" "no pull request"
assert_eq "only the GraphQL call was made" 1 "$(wc -l <"${TMP}/calls" | tr -d ' ')"
assert_status "the type URI is printed" 0 ev --print-type
assert_status "repo and sha are required" 2 ev --repo o/r
finish

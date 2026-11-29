#!/usr/bin/env bash
# Tests for .github/actions/api-budget/budget.sh with a stubbed gh.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
readonly SCRIPT="${HERE}/../../.github/actions/api-budget/budget.sh"

TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT
mkdir "${TMP}/bin"

# The stub gh serves the JSON in $RATE_JSON for `gh api rate_limit`.
cat >"${TMP}/bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ $1 == api && $2 == rate_limit ]] || { echo "unexpected gh call: $*" >&2; exit 2; }
printf '%s\n' "${RATE_JSON}"
STUB
chmod +x "${TMP}/bin/gh"
export PATH="${TMP}/bin:${PATH}"

rate() { # core_remaining graphql_remaining
  printf '{"resources":{"core":{"limit":5000,"remaining":%s,"reset":1700000000},"graphql":{"limit":5000,"remaining":%s,"reset":1700000000}}}' "$1" "$2"
}

export GITHUB_ENV="${TMP}/env" GITHUB_STEP_SUMMARY="${TMP}/summary" GITHUB_OUTPUT="${TMP}/out"
: >"${GITHUB_ENV}"
: >"${GITHUB_OUTPUT}"

RATE_JSON=$(rate 4990 4900) assert_status "start succeeds" 0 "${SCRIPT}" start
assert_eq "start records the snapshot" "JP_API_BUDGET_START=4990 4900 5000 1700000000" "$(cat "${GITHUB_ENV}")"

export RATE_JSON
RATE_JSON=$(rate 4985 4899)
JP_API_BUDGET_START="4990 4900 5000 1700000000" API_CALLS=5 assert_status "end succeeds" 0 "${SCRIPT}" end demo
assert_contains "end reports usage" "${OUT}" "| core (limit 5000) | 4990 | 4985 | 5 |"
assert_contains "end reports graphql usage" "${OUT}" "| graphql | 4900 | 4899 | 1 |"
assert_contains "end reports the script call count" "${OUT}" "Calls reported by scripts: 5"
assert_contains "end titles with the label" "${OUT}" "### API budget: demo"
assert_contains "end writes outputs" "$(cat "${GITHUB_OUTPUT}")" "used=5"

: >"${GITHUB_OUTPUT}"
RATE_JSON=$(rate 4000 4000)
assert_status "end without start is not fatal" 0 "${SCRIPT}" end demo
assert_contains "end without start warns" "${OUT}" "no start snapshot"
assert_contains "end without start reports unreported calls" "${OUT}" "Calls reported by scripts: unreported"

RATE_JSON=$(rate 4900 4000)
JP_API_BUDGET_START="4000 4000 5000 1" assert_status "a reset budget never reports negative use" 0 "${SCRIPT}" end demo
assert_contains "negative use clamps to zero" "$(cat "${GITHUB_OUTPUT}")" "used=0"

assert_status "unknown phase fails" 1 "${SCRIPT}" bogus
assert_contains "unknown phase prints usage" "${OUT}" "usage:"

finish

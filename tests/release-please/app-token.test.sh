#!/usr/bin/env bash
# The App token is minted twice before the job gives up, and a failed mint never falls back to the workflow token.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WF="${HERE}/../../.github/workflows/release-please.yaml"

step() { yq -r ".jobs.release.steps[] | select(.id == \"$1\") | $2" "${WF}"; }

assert_eq 'the first mint may fail' true "$(step app-token '.["continue-on-error"]')"
assert_eq 'the retry runs only after a failed first mint' "steps.app-token.outcome == 'failure'" "$(step app-token-retry '.if')"
assert_eq 'the retry cannot fail silently' null "$(step app-token-retry '.["continue-on-error"]')"
assert_eq 'both mints use the same pinned action' "$(step app-token '.uses')" "$(step app-token-retry '.uses')"
assert_eq 'the retry gets the same inputs' "$(step app-token '.with | tojson')" "$(step app-token-retry '.with | tojson')"
assert_eq 'a pause separates the attempts' "sleep 15" "$(yq -r '.jobs.release.steps[] | select(.name == "Wait before retrying the App token") | .run' "${WF}")"
# shellcheck disable=SC2016 # literal GitHub expression
assert_eq 'release-please takes the token of whichever mint worked' 'true' "$(step release '.with.token | contains("steps.app-token.outputs.token || steps.app-token-retry.outputs.token")')"
finish

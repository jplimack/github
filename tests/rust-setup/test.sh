#!/usr/bin/env bash
# Contract test for the rust-setup action's metadata: the inputs callers and rust-ci rely on, and the
# properties the SLSA rule needs (caching can be switched off for release builds, pins are full SHAs).
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly ACTION="${HERE}/../../.github/actions/rust-setup/action.yml"
ACTION_TEXT=$(cat "${ACTION}")
readonly ACTION_TEXT

has() { [[ ${ACTION_TEXT} == *"$1"* ]] && echo yes || echo no; }

for input in working-directory toolchain components cache tools; do
  assert_eq "declares the ${input} input" yes "$(has "  ${input}:")"
done
assert_eq "caching defaults on for CI" yes "$(has "default: 'true'")"
assert_eq "caching is switchable and documented for release builds" yes "$(has "Turn off for release builds")"
assert_eq "the cache step is conditional on the cache input" yes "$(has "if: inputs.cache == 'true'")"
assert_eq "exposes the installed version" yes "$(has "version:")"
assert_eq "it installs rustup when the runner image lacks it" yes "$(has "command -v rustup")"
# shellcheck disable=SC2016 # looking for the literal text of a shell expansion inside the YAML
assert_eq "components are passed one by one" yes "$(has '--component "$component"')"
assert_eq "no direct expression interpolation inside run blocks" no "$(awk '/run: \|/{r=1;next} r&&/^    - |^      [a-z-]+:/{r=0} r&&/\$\{\{/{print "bad"}' "${ACTION}" | head -1 | grep -q bad && echo yes || echo no)"
assert_eq "third-party actions are pinned to full SHAs" 0 "$(grep -E '^\s+uses: ' "${ACTION}" | grep -vcE '@[0-9a-f]{40} # v[0-9]')"
finish

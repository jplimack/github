#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
ROOT="${HERE}/../.."
script="${ROOT}/scripts/merge-release-config.sh"
live_config="${ROOT}/release-please-config.json"

title_pattern=$(jq -c '."pull-request-title-pattern"' "${ROOT}/release-please/presets/base.json")
build() { "${script}" build "$@"; }
field() { # <jq filter> <build args...>
  local filter=$1
  shift
  build "$@" | jq -c "${filter}"
}

# every preset resolves to the right release type and shares the base layer
for pair in simple:simple actions:simple go:go node:node rust:rust; do
  preset=${pair%%:*} type=${pair##*:}
  assert_eq "${preset}: release-type" "\"${type}\"" "$(field '."release-type"' --preset "${preset}")"
  assert_eq "${preset}: changelog sections come from base" "$(jq -c '."changelog-sections"' "${ROOT}/release-please/presets/base.json")" "$(field '."changelog-sections"' --preset "${preset}")"
  assert_eq "${preset}: title pattern comes from base" "${title_pattern}" "$(field '."pull-request-title-pattern"' --preset "${preset}")"
  assert_eq "${preset}: v prefix, no component" 'true false' "$(build --preset "${preset}" | jq -r '[."include-v-in-tag", ."include-component-in-tag"] | map(tostring) | join(" ")')"
  assert_eq "${preset}: single root package" '{".":{}}' "$(field .packages --preset "${preset}")"
  assert_eq "${preset}: no extends key leaks" 'false' "$(build --preset "${preset}" | jq 'has("extends")')"
done
assert_eq "actions adds marker files" '["README.md","action.yml"]' "$(field '."extra-files"' --preset actions)"
assert_eq "simple has no extra files" 'null' "$(field '."extra-files"' --preset simple)"

# dogfood: the preset must reproduce this repository's live config exactly
assert_eq "simple equals the live release-please-config.json" "$(jq -S . "${live_config}")" "$(build --preset simple | jq -S .)"
assert_status "check passes for the live config" 0 "${script}" check --preset simple --file "${live_config}"

# overrides
assert_eq "scalar override replaces" 'false' "$(field '."bump-minor-pre-major"' --preset go --overrides '{"bump-minor-pre-major": false}')"
assert_eq "array override replaces" '[{"type":"feat","section":"New"}]' "$(field '."changelog-sections"' --preset go --overrides '{"changelog-sections":[{"type":"feat","section":"New"}]}')"
assert_eq "nested objects merge" '{"component":"api","release-type":"node"}' "$(field '.packages["services/api"]' --preset go --overrides '{"packages":{"services/api":{"component":"api","release-type":"node"}}}')"
assert_eq "null deletes a key" 'false' "$(build --preset go --overrides '{"bump-patch-for-minor-pre-major": null}' | jq 'has("bump-patch-for-minor-pre-major")')"
mono='{"include-component-in-tag":true,"packages":{".":null,"services/api":{"release-type":"go","component":"api"},"web":{"release-type":"node"}}}'
assert_eq "monorepo drops the root package" '["services/api","web"]' "$(field '.packages | keys' --preset simple --overrides "${mono}")"
assert_eq "monorepo turns components on" 'true' "$(field '."include-component-in-tag"' --preset simple --overrides "${mono}")"
assert_eq "empty overrides change nothing" "$(build --preset go)" "$(build --preset go --overrides '{}')"
assert_eq "blank overrides change nothing" "$(build --preset go)" "$(build --preset go --overrides '')"

# bad input
assert_status "unknown preset is rejected" 1 "${script}" build --preset nope
assert_contains "unknown preset lists the choices" "${OUT}" 'go'
assert_status "path traversal in the preset name is rejected" 1 "${script}" build --preset ../../etc/passwd
assert_status "overrides that are not JSON are rejected" 1 "${script}" build --preset go --overrides 'not json'
assert_status "overrides that are an array are rejected" 1 "${script}" build --preset go --overrides '[1]'
assert_status "missing preset is a usage error" 1 "${script}" build
assert_status "unknown command is a usage error" 1 "${script}" frobnicate --preset go

# extends cycles stop
work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT
cp "${ROOT}"/release-please/presets/base.json "${work}/"
echo '{"extends":"b"}' >"${work}/a.json"
echo '{"extends":"a"}' >"${work}/b.json"
assert_status "extends cycle is rejected" 1 env RELEASE_PRESETS_DIR="${work}" "${script}" build --preset a
assert_contains "extends cycle says why" "${OUT}" 'too deeply'

# drift check
build --preset go >"${work}/ok.json"
assert_status "check passes on an identical file" 0 "${script}" check --preset go --file "${work}/ok.json"
jq '."release-type" = "simple"' "${work}/ok.json" >"${work}/drift.json"
assert_status "check fails on drift" 1 "${script}" check --preset go --file "${work}/drift.json"
assert_contains "drift shows the differing line" "${OUT}" 'release-type'
build --preset simple --overrides "${mono}" >"${work}/mono.json"
assert_status "check passes with matching overrides" 0 "${script}" check --preset simple --overrides "${mono}" --file "${work}/mono.json"
assert_status "check fails when the file is missing" 1 "${script}" check --preset go --file "${work}/missing.json"
jq -S . "${work}/ok.json" >"${work}/sorted.json"
assert_status "key order does not matter" 0 "${script}" check --preset go --file "${work}/sorted.json"

# floating tags default
assert_eq "auto is on for actions" true "$("${script}" floating --preset actions --input auto)"
for preset in simple go node rust base; do
  assert_eq "auto is off for ${preset}" false "$("${script}" floating --preset "${preset}" --input auto)"
done
assert_eq "true wins over auto" true "$("${script}" floating --preset go --input true)"
assert_eq "false wins over auto" false "$("${script}" floating --preset actions --input false)"
assert_status "bad floating value is rejected" 1 "${script}" floating --preset go --input maybe
finish

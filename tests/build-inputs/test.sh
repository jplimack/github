#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SCRIPT="${HERE}/../../scripts/build-inputs.sh"
readonly FIXTURE="${HERE}/fixture"
readonly SHA=9999999999999999999999999999999999999999
export BUILD_INPUTS_FETCH="${HERE}/fake-fetch.sh"

run() { "${SCRIPT}" --root "${FIXTURE}" --repo me/repo --sha "${SHA}" "$@" 2>/dev/null; }
q() { jq -r "$1" <<<"${OUT}"; }

assert_status "predicate builds from the entry workflow" 0 run --entry .github/workflows/entry.yaml --ref refs/heads/main
assert_eq "schema version" 1 "$(q .schemaVersion)"
assert_eq "source is recorded" "me/repo@${SHA}" "$(q '.source.repository + "@" + .source.sha')"
assert_eq "local entry workflow is listed at the running sha" "self ${SHA}" "$(q '.uses[] | select(.path == ".github/workflows/entry.yaml") | .origin + " " + .sha')"
assert_eq "nested local workflow is followed" 1 "$(q '[.uses[] | select(.path == ".github/workflows/nested.yaml")] | length')"
assert_eq "a leaf reached by two routes is listed once" 1 "$(q '[.uses[] | select(.path == ".github/actions/leaf")] | length')"
assert_eq "local files carry a content digest" 64 "$(q '.uses[] | select(.path == ".github/actions/leaf") | .sha256 | length')"
assert_eq "pinned third-party action keeps its version comment" "v7.0.1" "$(q '.uses[] | select(.repository == "actions/checkout") | .version')"
assert_eq "third-party action used twice is listed once" 1 "$(q '[.uses[] | select(.repository == "actions/checkout")] | length')"
assert_eq "transitive third-party use is found" "actions/cache" "$(q '.uses[] | select(.repository == "actions/cache") | .repository')"
assert_eq "transitive use records who pulled it in" "acme/composite/sub@2222222222222222222222222222222222222222" "$(q '.uses[] | select(.repository == "actions/cache") | .via')"
assert_eq "a tag is resolved to a commit" 3333333333333333333333333333333333333333 "$(q '.uses[] | select(.repository == "acme/loose") | .sha')"
assert_eq "a tag is flagged unpinned" false "$(q '.uses[] | select(.repository == "acme/loose") | .pinned')"
assert_eq "docker image by digest is pinned" true "$(q '.uses[] | select(.uses == "docker://alpine@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") | .pinned')"
assert_eq "unpinned list has the tag and the docker tag" "acme/loose@v1 docker://alpine:3" "$(q '.unpinned | join(" ")')"
assert_eq "text inside run blocks is not a reference" 0 "$(q '[.uses[] | select(.uses | test("nothing"))] | length')"

assert_status "strict fails on unpinned references" 3 run --entry .github/workflows/entry.yaml --strict
assert_status "tools and images are recorded" 0 run --entry .github/workflows/nested.yaml --tool go=1.27.1 --image "alpine@sha256:$(printf 'b%.0s' {1..64})" --image alpine:3
assert_eq "tool version" "go 1.27.1" "$(q '.tools[0] | .name + " " + .version')"
assert_eq "image digest is extracted" "sha256:$(printf 'b%.0s' {1..64})" "$(q '.baseImages[0].digest')"
assert_eq "an image by tag is unpinned" false "$(q '.baseImages[1].pinned')"
assert_status "strict also fails on an unpinned base image" 3 run --entry .github/workflows/nested.yaml --image alpine:3 --strict

printf 'actionlint\trhysd/actionlint\tsha256:%s\n' "$(printf 'c%.0s' {1..64})" >"${HERE}/tools-used.tmp"
assert_status "tools file rows become tools" 0 run --entry .github/workflows/nested.yaml --tools-file "${HERE}/tools-used.tmp" --lock "${HERE}/../../tools/images.lock"
rm -f "${HERE}/tools-used.tmp"
assert_eq "tool digest from run-tool" "sha256:$(printf 'c%.0s' {1..64})" "$(q '.tools[0].digest')"
assert_eq "tool version comes from the lock file" "$("${HERE}/../../scripts/lock-lookup.sh" --field tag "${HERE}/../../tools/images.lock" actionlint)" "$(q '.tools[0].version')"

assert_status "--all lists every workflow" 0 run --all
assert_eq "both workflows are entry points" 2 "$(q '.entrypoints | length')"
assert_status "a missing local reference is an error" 1 run --entry .github/workflows/missing.yaml
assert_status "no entry is an error" 1 run
finish

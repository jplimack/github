#!/usr/bin/env bash
# Contract test for node-release: the properties its security story depends on.
# shellcheck disable=SC2016 # the searched text contains literal GitHub expressions, not shell expansions
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly WORKFLOW="${HERE}/../../.github/workflows/node-release.yaml"
TEXT=$(cat "${WORKFLOW}")
readonly TEXT

has() { [[ ${TEXT} == *"$1"* ]] && echo yes || echo no; }

assert_eq "the package is packed with the dependency cache off" yes "$(has "cache: 'false'")"
assert_eq "verification is pinned to the calling workflow path" yes "$(has 'signer-workflow: ${{ job.workflow_repository }}/${{ job.workflow_file_path }}')"
assert_eq "verification is pinned to the calling workflow commit" yes "$(has 'signer-digest: ${{ job.workflow_sha }}')"
assert_eq "npm provenance is on by default and can be turned off" yes "$(has "provenance:
        description: Ask npm for its own provenance when publishing. GitHub Packages rejects it; the attestations made here still cover the tarballs.
        type: boolean
        default: true")"
assert_eq "the publish script asks npm for provenance when told to" yes "$([[ $(cat "${HERE}/../../scripts/node-release-publish.sh") == *'--provenance'* ]] && echo yes || echo no)"
assert_eq "publishing is off by default" yes "$(has "publish:
        description: Publish every tarball to the registry after it has been signed and verified, with the same bytes that were signed.
        type: boolean
        default: false")"
assert_eq "publishing reads the tarballs from the signed dist directory" yes "$(has 'DIST: dist')"
assert_eq "the release job may write packages for GitHub Packages" yes "$(has 'packages: write')"
assert_eq "the signing job can mint an OIDC token" yes "$(has 'id-token: write')"
assert_eq "the signing job can write attestations" yes "$(has 'attestations: write')"
assert_eq "signing runs after the package is packed" yes "$(has 'needs: pack')"
assert_eq "the top-level permissions are read-only" yes "$(has $'permissions:\n  contents: read\n\njobs:')"
assert_eq "no direct expression interpolation inside run blocks" 0 "$(awk '/run: \|/{r=1;next} r&&/^      - |^    [a-z-]+:|^  [a-z-]+:/{r=0} r&&/\$\{\{/{n++} END{print n+0}' "${WORKFLOW}")"
assert_eq "third-party actions are pinned to full SHAs" 0 "$(grep -E '^\s+(- )?uses: ' "${WORKFLOW}" | grep -vcE 'uses: \./|@[0-9a-f]{40} # v[0-9]' || true)"
finish

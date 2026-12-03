#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SBOM="${HERE}/../../.github/actions/sbom/sbom.sh"

TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT
mkdir -p "${TMP}/bin"
# A stand-in for docker records the command so the container flags are checked without a container.
printf '#!/usr/bin/env bash\necho "docker $*" >&2\n' >"${TMP}/bin/docker"
chmod +x "${TMP}/bin/docker"
export PATH="${TMP}/bin:${PATH}"

cd "${HERE}"
assert_status "an unknown format is rejected" 1 "${SBOM}" fixture bogus /dev/null
assert_status "a tag reference is rejected" 1 "${SBOM}" alpine:3 spdx-json /dev/null
assert_contains "rejection explains the rule" "${OUT}" "neither a workspace path nor an image pinned by digest"

assert_status "a directory target runs syft with no network" 0 "${SBOM}" fixture spdx-json /dev/null
assert_contains "syft source is the mounted directory" "${OUT}" "scan dir:/work/fixture"
assert_contains "the digest-pinned syft image runs" "${OUT}" "ghcr.io/anchore/syft@sha256:"
assert_contains "no network for a directory" "${OUT}" "--network none"
assert_contains "the self-checkout at the target root is left out" "${OUT}" "--exclude ./.jp/**"
assert_status "a digest target runs with network" 0 "${SBOM}" ghcr.io/x/y@sha256:abc spdx-json /dev/null
assert_contains "registry source" "${OUT}" "scan registry:ghcr.io/x/y@sha256:abc"
assert_contains "network is on for registry sources" "${OUT}" "--network bridge"
assert_contains "registry credentials are passed through by name" "${OUT}" "--env SYFT_REGISTRY_AUTH_PASSWORD"
finish

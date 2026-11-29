#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly SUMS="${HERE}/../../scripts/release-checksums.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

mkdir -p "${TMP}/dist/sub"
printf 'one' >"${TMP}/dist/b.tgz"
printf 'two' >"${TMP}/dist/a.tgz"
printf 'nested' >"${TMP}/dist/sub/c.tgz"
assert_status "writes the checksums" 0 "${SUMS}" "${TMP}/dist"
assert_eq "sorted, relative names, top level only" "a.tgz b.tgz" "$(awk '{print $2}' "${TMP}/dist/SHA256SUMS" | tr '\n' ' ' | sed 's/ $//')"
assert_eq "the digest of a.tgz" "$(printf 'two' | shasum -a 256 | cut -d' ' -f1)" "$(awk '$2=="a.tgz"{print $1}' "${TMP}/dist/SHA256SUMS")"
assert_status "running again replaces the file and never lists itself" 0 "${SUMS}" "${TMP}/dist"
assert_eq "still two entries" 2 "$(wc -l <"${TMP}/dist/SHA256SUMS" | tr -d ' ')"
assert_status "the sums verify" 0 bash -c "cd '${TMP}/dist' && (sha256sum -c SHA256SUMS 2>/dev/null || shasum -a 256 -c SHA256SUMS)"
mkdir "${TMP}/empty"
assert_status "an empty directory is an error" 1 "${SUMS}" "${TMP}/empty"
assert_status "a missing directory is an error" 1 "${SUMS}" "${TMP}/none"
assert_status "no argument is a usage error" 2 "${SUMS}"
finish

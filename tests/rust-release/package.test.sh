#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PACKAGE="${HERE}/../../scripts/rust-package.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

mkdir -p "${TMP}/target/x86_64-unknown-linux-gnu/release" "${TMP}/target/x86_64-pc-windows-msvc/release"
echo bin >"${TMP}/target/x86_64-unknown-linux-gnu/release/app"
echo bin >"${TMP}/target/x86_64-pc-windows-msvc/release/app.exe"
cd "${TMP}"
echo licence >LICENSE

assert_status "a linux target builds a tar.gz" 0 "${PACKAGE}" x86_64-unknown-linux-gnu app 1.2.3 target out
assert_eq "archive name (absolute)" "${TMP}/out/app_1.2.3_x86_64-unknown-linux-gnu.tar.gz" "$(tail -1 <<<"${OUT}")"
assert_eq "the archive holds the binary and the licence" "./ ./LICENSE ./app" "$(tar -tzf out/app_1.2.3_x86_64-unknown-linux-gnu.tar.gz | sort | tr '\n' ' ' | sed 's/ $//')"
if command -v zip >/dev/null 2>&1; then
  assert_status "a windows target builds a zip with an .exe" 0 "${PACKAGE}" x86_64-pc-windows-msvc app 1.2.3 target out
  assert_contains "the exe is packaged" "$(unzip -l out/app_1.2.3_x86_64-pc-windows-msvc.zip)" "app.exe"
fi
assert_status "a binary that was not built is an error" 1 "${PACKAGE}" aarch64-apple-darwin app 1.2.3 target out
assert_contains "says which file" "${OUT}" "was not built"
assert_status "an unsafe name is rejected" 1 "${PACKAGE}" x86_64-unknown-linux-gnu "../x" 1.2.3 target out
assert_status "an unsafe triple is rejected" 1 "${PACKAGE}" "a/b" app 1.2.3 target out
assert_status "missing arguments are a usage error" 2 "${PACKAGE}" x
finish

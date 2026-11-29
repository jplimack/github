#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly BUILD="${HERE}/../../scripts/go-build.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake go that records GOOS/GOARCH/CGO_ENABLED and its arguments, then writes the -o file.
mkdir -p "${TMP}/bin"
cat >"${TMP}/bin/go" <<'FAKE'
#!/usr/bin/env bash
echo "GOOS=${GOOS} GOARCH=${GOARCH} CGO=${CGO_ENABLED} $*" >>"${FAKE_LOG}"
while [[ $# -gt 0 ]]; do
  if [[ $1 == -o ]]; then echo binary >"$2"; fi
  shift
done
FAKE
chmod +x "${TMP}/bin/go"
export PATH="${TMP}/bin:${PATH}" FAKE_LOG="${TMP}/log"
cd "${TMP}"
echo licence >LICENSE

assert_status "linux builds a tar.gz" 0 "${BUILD}" linux/arm64 app 1.2.3 ./cmd/app "-s -w" "${TMP}/out"
assert_eq "archive name" "${TMP}/out/app_1.2.3_linux_arm64.tar.gz" "$(tail -1 <<<"${OUT}")"
assert_contains "cgo is off and the target is set" "$(cat "${FAKE_LOG}")" "GOOS=linux GOARCH=arm64 CGO=0"
assert_contains "trimpath and ldflags" "$(cat "${FAKE_LOG}")" "-trimpath -ldflags -s -w"
assert_contains "the package is built" "$(cat "${FAKE_LOG}")" "./cmd/app"
assert_eq "the archive holds the binary and the licence" "./ ./LICENSE ./app" "$(tar -tzf "${TMP}/out/app_1.2.3_linux_arm64.tar.gz" | sort | tr '\n' ' ' | sed 's/ $//')"
if command -v zip >/dev/null 2>&1; then
  assert_status "windows builds a zip with an .exe" 0 "${BUILD}" windows/amd64 app 1.2.3 . "" "${TMP}/out"
  assert_eq "zip name" "${TMP}/out/app_1.2.3_windows_amd64.zip" "${OUT}"
  assert_contains "the exe is in the zip" "$(unzip -l "${TMP}/out/app_1.2.3_windows_amd64.zip")" "app.exe"
fi
assert_status "a bad target is rejected" 1 "${BUILD}" linux app 1.2.3 . "" "${TMP}/out"
assert_status "an unsafe binary name is rejected" 1 "${BUILD}" linux/amd64 "../evil" 1.2.3 . "" "${TMP}/out"
assert_status "missing arguments are a usage error" 2 "${BUILD}" linux/amd64 app
finish

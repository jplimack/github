#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly ZIP="${HERE}/../../scripts/go-module-zip.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake go: `mod download -json mod@ver` succeeds from the FAIL_UNTIL-th call, then reports a zip and a sum.
echo zipdata >"${TMP}/proxy.zip"
cat >"${TMP}/go" <<FAKE
#!/usr/bin/env bash
n=\$(cat "${TMP}/calls" 2>/dev/null || echo 0)
n=\$((n + 1))
echo "\${n}" >"${TMP}/calls"
echo "\$*" >>"${TMP}/args"
if [[ \${n} -lt \${FAIL_UNTIL:-1} ]]; then exit 1; fi
printf '{"Zip":"${TMP}/proxy.zip","Sum":"h1:abc="}'
FAKE
chmod +x "${TMP}/go"
export GO_BIN="${TMP}/go" RETRY_SLEEP=0
reset() { rm -f "${TMP}/calls" "${TMP}/args"; }

reset
assert_status "a root module tag" 0 "${ZIP}" github.com/o/r v0.1.0 "${TMP}/out"
assert_contains "the zip path is reported" "${OUT}" "path=${TMP}/out/r-v0.1.0.zip"
assert_contains "the file name is reported" "${OUT}" "name=r-v0.1.0.zip"
assert_contains "the go.sum hash is reported" "${OUT}" "sum=h1:abc="
assert_eq "the proxy zip was copied" zipdata "$(cat "${TMP}/out/r-v0.1.0.zip")"
assert_contains "it asks the proxy for the module at the version" "$(cat "${TMP}/args")" "mod download -json github.com/o/r@v0.1.0"

reset
assert_status "a submodule tag keeps its directory in the module and the name" 0 "${ZIP}" github.com/o/r pkg/transport/grpc/v0.2.0 "${TMP}/out2"
assert_contains "the module path includes the directory" "$(cat "${TMP}/args")" "github.com/o/r/pkg/transport/grpc@v0.2.0"
assert_contains "the name includes the directory" "${OUT}" "name=r-pkg-transport-grpc-v0.2.0.zip"

reset
FAIL_UNTIL=3 assert_status "the download is retried until the proxy has the tag" 0 "${ZIP}" github.com/o/r v1.0.0 "${TMP}/out3"
assert_eq "it took three attempts" 3 "$(cat "${TMP}/calls")"
reset
FAIL_UNTIL=99 ATTEMPTS=2 assert_status "it gives up after the attempts" 1 "${ZIP}" github.com/o/r v1.0.0 "${TMP}/out4"
assert_contains "and says why" "${OUT}" "no github.com/o/r@v1.0.0 after 2 attempts"
assert_eq "it stopped at the limit" 2 "$(cat "${TMP}/calls")"

assert_status "a pre-release tag is accepted" 0 "${ZIP}" github.com/o/r v1.0.0-rc.1 "${TMP}/out5"
assert_status "a branch name is refused" 1 "${ZIP}" github.com/o/r main "${TMP}/out6"
assert_status "a tag with shell characters is refused" 1 "${ZIP}" github.com/o/r 'v1.0.0;rm' "${TMP}/out7"
assert_status "a bare name is not a module path" 1 "${ZIP}" repo v1.0.0 "${TMP}/out8"
assert_status "missing arguments are a usage error" 2 "${ZIP}" github.com/o/r
finish

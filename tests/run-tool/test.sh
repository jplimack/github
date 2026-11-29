#!/usr/bin/env bash
# Tests lock-lookup.sh and run-tool.sh with a fake docker that records its arguments.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly LOOKUP="${HERE}/../../scripts/lock-lookup.sh"
readonly RUN="${HERE}/../../scripts/run-tool.sh"
readonly REAL_LOCK="${HERE}/../../tools/images.lock"
readonly DIGEST=sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef

TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT
mkdir -p "${TMP}/bin" "${TMP}/ws"
readonly LOCK="${TMP}/lock"

cat >"${LOCK}" <<EOF
# comment line

demo example/demo ${DIGEST} none # renovate: datasource=docker depName=example/demo tag=1.0
signed ghcr.io/o/signed ${DIGEST} gh-attestation:o
cosigned ghcr.io/o/cosigned ${DIGEST} cosign:https://issuer.example=^https://example/.*\$
EOF

cat >"${TMP}/bin/docker" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >"${FAKE_DIR}/docker.args"
echo "${FAKE_OUTPUT:-fake tool output}"
exit "${FAKE_DOCKER_STATUS:-0}"
EOF
cat >"${TMP}/bin/gh" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >"${FAKE_DIR}/gh.args"
exit "${FAKE_GH_STATUS:-0}"
EOF
cat >"${TMP}/bin/cosign" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >"${FAKE_DIR}/cosign.args"
EOF
chmod +x "${TMP}/bin/"*
export FAKE_DIR="${TMP}"
export PATH="${TMP}/bin:${PATH}"

args() { tr '\n' ' ' <"${TMP}/docker.args"; }

echo "lock-lookup"
assert_status "ref is image@digest" 0 "${LOOKUP}" "${LOCK}" demo
assert_eq "ref value" "example/demo@${DIGEST}" "${OUT}"
assert_status "field tag reads the renovate comment" 0 "${LOOKUP}" --field tag "${LOCK}" demo
assert_eq "tag" "1.0" "${OUT}"
assert_status "field tag without a comment is unknown" 0 "${LOOKUP}" --field tag "${LOCK}" signed
assert_eq "unknown tag" "unknown" "${OUT}"
assert_status "field digest" 0 "${LOOKUP}" --field digest "${LOCK}" demo
assert_eq "digest value" "${DIGEST}" "${OUT}"
assert_status "unknown tool fails" 1 "${LOOKUP}" "${LOCK}" nope
assert_contains "unknown tool says so" "${OUT}" "not listed"
printf 'bad img/x sha256:abc none\n' >"${TMP}/bad"
assert_status "short digest is rejected" 1 "${LOOKUP}" "${TMP}/bad" bad
printf 'bad img/x:latest %s none\n' "${DIGEST}" >"${TMP}/bad"
assert_status "tagged image is rejected" 1 "${LOOKUP}" "${TMP}/bad" bad
printf 'bad img/x %s\n' "${DIGEST}" >"${TMP}/bad"
assert_status "missing verify is rejected" 1 "${LOOKUP}" "${TMP}/bad" bad
printf 'dup a/b %s none\ndup a/b %s none\n' "${DIGEST}" "${DIGEST}" >"${TMP}/bad"
assert_status "duplicate tool is rejected" 1 "${LOOKUP}" "${TMP}/bad" dup
assert_status "the real lock file parses" 0 "${LOOKUP}" "${REAL_LOCK}" actionlint

echo "run-tool"
assert_status "default run succeeds" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" -- -a "b c"
for want in "--rm" "--cap-drop ALL" "--security-opt no-new-privileges" "--read-only" "--network none" "example/demo@${DIGEST} -a b c"; do
  assert_contains "docker gets '${want}'" "$(args)" "${want}"
done
assert_contains "workspace is read-only" "$(args)" "${TMP}/ws:/work:ro"
assert_contains "runs as the caller, not root" "$(args)" "--user $(id -u):$(id -g)"

assert_status "write and network opt-ins" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --write --network --entrypoint /bin/x
assert_contains "workspace is writable" "$(args)" "${TMP}/ws:/work "
assert_contains "network is on" "$(args)" "--network bridge"
assert_contains "entrypoint is overridden" "$(args)" "--entrypoint /bin/x"

FAKE_DOCKER_STATUS=3 assert_status "tool exit code is passed through" 3 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws"
assert_status "unknown tool fails before docker" 1 "${RUN}" --lock "${LOCK}" --tool nope --workspace "${TMP}/ws"
assert_status "missing workspace fails" 1 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/none"

: >"${TMP}/out"
: >"${TMP}/summary"
GITHUB_OUTPUT="${TMP}/out" GITHUB_STEP_SUMMARY="${TMP}/summary" RUNNER_TEMP="${TMP}" \
  assert_status "outputs and summary" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --summary --log "${TMP}/log"
assert_contains "digest output" "$(cat "${TMP}/out")" "digest=${DIGEST}"
assert_contains "summary names the digest" "$(cat "${TMP}/summary")" "example/demo@${DIGEST}"
assert_contains "summary carries tool output" "$(cat "${TMP}/summary")" "fake tool output"
assert_contains "log file written" "$(cat "${TMP}/log")" "fake tool output"
assert_contains "usage list for build-inputs" "$(cat "${TMP}/jp-tools-used.tsv")" "demo"

: >"${TMP}/summary"
GITHUB_STEP_SUMMARY="${TMP}/summary" assert_status "summary without a log file" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --summary
assert_contains "summary has the output" "$(cat "${TMP}/summary")" "fake tool output"

: >"${TMP}/out"
FAKE_DOCKER_STATUS=1 FAKE_OUTPUT='a.yaml:1:2: oops' GITHUB_OUTPUT="${TMP}/out" assert_status "annotate keeps the tool exit code" 1 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --annotate
assert_contains "finding becomes an annotation" "${OUT}" "::error file=a.yaml,line=1,col=2::oops"
assert_contains "exit code output" "$(cat "${TMP}/out")" "exit-code=1"
assert_status "extra mounts and env pass-through" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --mount /host/out:/out --mount /host/cache:/cache:ro --env TRIVY_USERNAME
assert_contains "extra mount" "$(args)" "--volume /host/out:/out "
assert_contains "extra read-only mount" "$(args)" "--volume /host/cache:/cache:ro"
assert_contains "env name is passed" "$(args)" "--env TRIVY_USERNAME"
printf 'one\ntwo\n' >"${TMP}/argsfile"
assert_status "mounts and an args file together" 0 "${RUN}" --lock "${LOCK}" --tool demo --workspace "${TMP}/ws" --mount /host/out:/out --args-file "${TMP}/argsfile" -- first
AFTER_IMAGE=$(args)
AFTER_IMAGE=${AFTER_IMAGE#*"example/demo@${DIGEST} "}
assert_eq "only the tool's own arguments follow the image, args file last" "first one two " "${AFTER_IMAGE}"

echo "verification"
assert_status "gh attestation is verified" 0 "${RUN}" --lock "${LOCK}" --tool signed --workspace "${TMP}/ws"
assert_contains "gh gets the owner" "$(tr '\n' ' ' <"${TMP}/gh.args")" "--owner o"
rm -f "${TMP}/docker.args"
FAKE_GH_STATUS=1 assert_status "failed attestation stops the run" 1 "${RUN}" --lock "${LOCK}" --tool signed --workspace "${TMP}/ws"
assert_eq "docker never ran" "no" "$([[ -f ${TMP}/docker.args ]] && echo yes || echo no)"
assert_status "cosign is verified" 0 "${RUN}" --lock "${LOCK}" --tool cosigned --workspace "${TMP}/ws"
assert_contains "cosign gets the issuer" "$(tr '\n' ' ' <"${TMP}/cosign.args")" "--certificate-oidc-issuer https://issuer.example"
finish

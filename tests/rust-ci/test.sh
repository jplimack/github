#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly STAGE="${HERE}/../../scripts/rust-ci-stage.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake cargo that records its arguments and RUSTDOCFLAGS, and lists two fuzz targets.
mkdir -p "${TMP}/bin"
cat >"${TMP}/bin/cargo" <<'FAKE'
#!/usr/bin/env bash
printf '%s|%s\n' "$*" "${RUSTDOCFLAGS:-}" >>"${FAKE_LOG}"
if [[ $* == *"fuzz list"* ]]; then printf 'alpha\nbeta\n'; fi
exit "${FAKE_RC:-0}"
FAKE
chmod +x "${TMP}/bin/cargo"
export PATH="${TMP}/bin:${PATH}" FAKE_LOG="${TMP}/log"
last() { tail -1 "${FAKE_LOG}"; }
reset() { : >"${FAKE_LOG}"; }

reset
assert_status "fmt checks every package" 0 "${STAGE}" fmt
assert_eq "fmt command" "fmt --all --check|" "$(last)"
reset
assert_status "lint denies warnings by default" 0 "${STAGE}" lint
assert_eq "clippy command" "clippy --all-targets --all-features -- -D warnings|" "$(last)"
reset
RUST_CI_DENY_WARNINGS=false RUST_CI_CLIPPY_ARGS="--workspace" assert_status "lint without deny-warnings and with extra args" 0 "${STAGE}" lint
assert_eq "clippy extra args" "clippy --all-targets --all-features --workspace|" "$(last)"
reset
assert_status "test uses cargo test" 0 "${STAGE}" test
assert_eq "test command" "test --all-features|" "$(last)"
reset
RUST_CI_NEXTEST=true RUST_CI_TEST_ARGS="--no-fail-fast -j 2" assert_status "nextest with extra args" 0 "${STAGE}" test
assert_eq "nextest command" "nextest run --all-features --no-fail-fast -j 2|" "$(last)"
reset
assert_status "doc denies rustdoc warnings" 0 "${STAGE}" doc
assert_eq "doc command" "doc --no-deps --all-features|-D warnings" "$(last)"
reset
RUST_CI_MSRV=1.80.0 assert_status "msrv checks on the old toolchain" 0 "${STAGE}" msrv
assert_eq "msrv command" "+1.80.0 check --all-targets --all-features|" "$(last)"
assert_status "msrv without a version is an error" 1 "${STAGE}" msrv
reset
RUST_CI_FUZZ_TIME=2m assert_status "fuzz runs every target" 0 "${STAGE}" fuzz
assert_eq "second target ran last, for 120 seconds" "+nightly fuzz run beta -- -max_total_time=120|" "$(last)"
assert_contains "first target ran too" "$(cat "${FAKE_LOG}")" "fuzz run alpha"
RUST_CI_FUZZ_TIME=soon assert_status "an unreadable fuzz time is an error" 1 "${STAGE}" fuzz
reset
assert_status "audit" 0 "${STAGE}" audit
assert_eq "audit command" "audit|" "$(last)"
reset
assert_status "deny" 0 "${STAGE}" deny
assert_eq "deny command" "deny check|" "$(last)"
reset
RUST_CI_BUILD_ARGS="--locked" assert_status "release build" 0 "${STAGE}" build
assert_eq "build command" "build --release --all-features --locked|" "$(last)"

# shellcheck disable=SC2016 # the command is meant to reach the stage script unexpanded
RUST_CI_INTEGRATION='test "$GREETING" = hi' RUST_CI_STAGE_ENV=$'GREETING=hi\n' assert_status "integration runs with its env" 0 "${STAGE}" integration
RUST_CI_INTEGRATION='false' assert_status "a failing integration command fails the stage" 1 "${STAGE}" integration
assert_status "integration without a command is an error" 1 "${STAGE}" integration
RUST_CI_E2E_SETUP='touch "'"${TMP}"'/setup-ran"' RUST_CI_E2E='true' assert_status "e2e runs setup first" 0 "${STAGE}" e2e
assert_eq "setup ran" yes "$([[ -f ${TMP}/setup-ran ]] && echo yes || echo no)"
RUST_CI_INTEGRATION='true' RUST_CI_STAGE_ENV='NOEQUALS' assert_status "a malformed env line is rejected" 1 "${STAGE}" integration
FAKE_RC=1 assert_status "a failing cargo fails the stage" 1 "${STAGE}" fmt
assert_status "an unknown stage is a usage error" 2 "${STAGE}" nope
assert_status "no stage is a usage error" 2 "${STAGE}"
finish

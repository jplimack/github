#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly CHECK="${HERE}/../../scripts/helm-check.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A fake run-tool that records its arguments, one call per line, and exits with FAKE_RC.
cat >"${TMP}/run-tool" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${FAKE_LOG}"
exit "${FAKE_RC:-0}"
FAKE
chmod +x "${TMP}/run-tool"
export RUN_TOOL="${TMP}/run-tool" FAKE_LOG="${TMP}/calls"
cd "${HERE}/../.."
CHARTS=tests/helm-lint/good/charts

assert_status "plan sorts and de-duplicates" 0 "${CHECK}" plan "lint, ct,lint"
assert_eq "plan output" '["ct","lint"]' "${OUT}"
assert_status "an empty plan is an empty array" 0 "${CHECK}" plan ""
assert_eq "empty plan output" '[]' "${OUT}"
assert_status "an unknown check is rejected" 2 "${CHECK}" plan "lint,nope"
assert_contains "names the unknown check" "${OUT}" "nope"

assert_status "charts finds the chart directory" 0 "${CHECK}" charts "${CHARTS}"
assert_eq "chart path" "${CHARTS}/good-app" "${OUT}"
assert_status "a missing directory has no charts" 0 "${CHECK}" charts "${TMP}/none"
assert_eq "no output" "" "${OUT}"

: >"${FAKE_LOG}"
assert_status "lint passes when the tool passes" 0 "${CHECK}" run lint "${CHARTS}" 1.33.0
assert_contains "helm lint runs strict on the chart" "$(cat "${FAKE_LOG}")" "--entrypoint /usr/bin/helm"
assert_contains "lint arguments" "$(cat "${FAKE_LOG}")" "-- lint ${CHARTS}/good-app --strict"

FAKE_RC=1 assert_status "tool exit 1 is findings" 1 "${CHECK}" run lint "${CHARTS}" 1.33.0
FAKE_RC=125 assert_status "docker failure is an infrastructure error" 2 "${CHECK}" run lint "${CHARTS}" 1.33.0
assert_contains "says it could not run" "${OUT}" "could not run"

: >"${FAKE_LOG}"
assert_status "kubeconform renders then validates" 0 "${CHECK}" run kubeconform "${CHARTS}" 1.31.0
assert_contains "renders with helm" "$(sed -n 1p "${FAKE_LOG}")" "template good-app ${CHARTS}/good-app --output-dir .helm-rendered/good-app"
assert_contains "validates the render with the kube version" "$(sed -n 2p "${FAKE_LOG}")" "-kubernetes-version 1.31.0 .helm-rendered/good-app"
assert_contains "kubeconform may use the network" "$(sed -n 2p "${FAKE_LOG}")" "--network"
assert_eq "the render directory is cleaned up" "no" "$([[ -e .helm-rendered ]] && echo yes || echo no)"

: >"${FAKE_LOG}"
assert_status "kube-linter without a config" 0 "${CHECK}" run kube-linter "${CHARTS}" 1.33.0
assert_contains "no --config flag" "$(cat "${FAKE_LOG}")" "-- lint ${CHARTS}/good-app"
: >"${FAKE_LOG}"
assert_status "kube-linter with a config" 0 "${CHECK}" run kube-linter "${CHARTS}" 1.33.0 cfg.yaml
assert_contains "passes --config" "$(cat "${FAKE_LOG}")" "--config cfg.yaml"
: >"${FAKE_LOG}"
assert_status "ct lints the chart" 0 "${CHECK}" run ct "${CHARTS}" 1.33.0
assert_contains "ct skips the checks that need a remote" "$(cat "${FAKE_LOG}")" "--validate-maintainers=false --check-version-increment=false"
assert_status "helm-docs on the committed chart finds no drift" 0 "${CHECK}" run helm-docs "${CHARTS}" 1.33.0
assert_status "an unknown check is a usage error" 2 "${CHECK}" run nope "${CHARTS}" 1.33.0
assert_status "missing arguments are a usage error" 2 "${CHECK}" run lint
finish

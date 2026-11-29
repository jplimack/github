#!/usr/bin/env bash
# Tests the config resolver and the annotation converter used by the actionlint workflow.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly CONFIG="${HERE}/../../scripts/actionlint-config.sh"
readonly ANNOTATE="${HERE}/../../scripts/annotate.sh"

TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

cat >"${TMP}/shared.yaml" <<'EOF'
self-hosted-runner:
  labels: [a, b]
paths:
  x/**:
    ignore: ['r1']
EOF
cat >"${TMP}/local.yaml" <<'EOF'
self-hosted-runner:
  labels: [b, c]
paths:
  x/**:
    ignore: ['r2']
  y/**:
    ignore: ['r3']
config-variables: [V]
EOF

assert_status "shared copies the shared file" 0 "${CONFIG}" shared "${TMP}/shared.yaml" "${TMP}/local.yaml" "${TMP}/out.yaml"
assert_eq "shared output equals shared input" "$(cat "${TMP}/shared.yaml")" "$(cat "${TMP}/out.yaml")"
assert_status "local copies the local file" 0 "${CONFIG}" local "${TMP}/shared.yaml" "${TMP}/local.yaml" "${TMP}/out.yaml"
assert_eq "local output equals local input" "$(cat "${TMP}/local.yaml")" "$(cat "${TMP}/out.yaml")"
assert_status "local without a local file fails" 1 "${CONFIG}" local "${TMP}/shared.yaml" "${TMP}/none.yaml" "${TMP}/out.yaml"

assert_status "merged merges" 0 "${CONFIG}" merged "${TMP}/shared.yaml" "${TMP}/local.yaml" "${TMP}/out.yaml"
assert_eq "label lists are unioned without duplicates" "a,b,c" "$(yq -r '.self-hosted-runner.labels | join(",")' "${TMP}/out.yaml")"
assert_eq "ignore lists under one glob are concatenated" "r1,r2" "$(yq -r '.paths["x/**"].ignore | join(",")' "${TMP}/out.yaml")"
assert_eq "keys only in local are kept" "r3" "$(yq -r '.paths["y/**"].ignore[0]' "${TMP}/out.yaml")"
assert_eq "top-level keys only in local are kept" "V" "$(yq -r '.config-variables[0]' "${TMP}/out.yaml")"
assert_status "merged is idempotent" 0 "${CONFIG}" merged "${TMP}/shared.yaml" "${TMP}/out.yaml" "${TMP}/out2.yaml"
assert_eq "merging the result again changes nothing" "$(cat "${TMP}/out.yaml")" "$(cat "${TMP}/out2.yaml")"
assert_status "merged without a local file uses shared" 0 "${CONFIG}" merged "${TMP}/shared.yaml" "${TMP}/none.yaml" "${TMP}/out.yaml"
assert_eq "shared only" "$(cat "${TMP}/shared.yaml")" "$(cat "${TMP}/out.yaml")"
assert_status "unknown mode fails" 1 "${CONFIG}" other "${TMP}/shared.yaml" "${TMP}/local.yaml" "${TMP}/out.yaml"
assert_status "wrong argument count fails" 2 "${CONFIG}" shared

printf '.github/workflows/a.yaml:3:9: bad thing 100%% [kind]\nnot a finding\n   | ^~~~\nx.sh:10:2: second\n' >"${TMP}/log"
assert_status "annotate converts findings" 0 "${ANNOTATE}" <"${TMP}/log"
OUT=$("${ANNOTATE}" <"${TMP}/log")
assert_eq "one annotation per finding, others ignored" "2" "$(wc -l <<<"${OUT}" | tr -d ' ')"
assert_contains "first annotation" "${OUT}" "::error file=.github/workflows/a.yaml,line=3,col=9::bad thing 100%25 [kind]"
assert_contains "second annotation" "${OUT}" "::error file=x.sh,line=10,col=2::second"
finish

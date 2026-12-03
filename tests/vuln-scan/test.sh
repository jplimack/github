#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly ACTION="${HERE}/../../.github/actions/vuln-scan"
readonly REPORT="${HERE}/report.json"

assert_status "counts are reported per severity" 0 "${ACTION}/gate.sh" "${REPORT}" none
assert_eq "counts" '{"UNKNOWN":0,"LOW":0,"MEDIUM":2,"HIGH":0,"CRITICAL":1}' "${OUT}"
assert_status "a critical finding fails at CRITICAL" 2 "${ACTION}/gate.sh" "${REPORT}" CRITICAL
assert_status "a critical finding fails at LOW" 2 "${ACTION}/gate.sh" "${REPORT}" LOW
assert_status "severity none never fails" 0 "${ACTION}/gate.sh" "${REPORT}" none
assert_status "a report with no results passes" 0 "${ACTION}/gate.sh" "${HERE}/empty.json" CRITICAL
assert_status "an unknown severity name is rejected" 1 "${ACTION}/gate.sh" "${REPORT}" SEVERE
assert_status "a missing report is rejected" 1 "${ACTION}/gate.sh" "${HERE}/nope.json" CRITICAL

assert_status "findings lists the blocking finding" 0 "${ACTION}/findings.sh" "${REPORT}" CRITICAL
assert_contains "findings row carries id, package, versions" "${OUT}" "| package-lock.json | CRITICAL | CVE-1 | a | 1 | 2 |"
assert_eq "findings at CRITICAL lists only that finding" 3 "$(wc -l <<<"${OUT}" | tr -d ' ')"
assert_status "findings at MEDIUM lists all three" 0 "${ACTION}/findings.sh" "${REPORT}" MEDIUM
assert_contains "findings at MEDIUM includes a medium" "${OUT}" "CVE-2"
assert_status "findings on a clean report is only the header" 0 "${ACTION}/findings.sh" "${HERE}/empty.json" LOW
assert_status "findings on a missing report is rejected" 1 "${ACTION}/findings.sh" "${HERE}/nope.json" LOW

assert_status "predicate builds" 0 "${ACTION}/predicate.sh" "${REPORT}" "${HERE}/db-metadata.json" "img@sha256:abc" v1 CRITICAL pkg
assert_eq "predicate lists every finding" 3 "$(jq '.scanner.result | length' <<<"${OUT}")"
assert_eq "predicate records the database date" "2026-11-29T06:00:00Z" "$(jq -r '.scanner.db.lastUpdate' <<<"${OUT}")"
assert_eq "predicate records the scanner image" "img@sha256:abc" "$(jq -r '.scanner.uri' <<<"${OUT}")"
assert_eq "predicate records the threshold" CRITICAL "$(jq -r '.metadata.failOnSeverity' <<<"${OUT}")"

assert_status "tags are refused for image scans" 1 "${ACTION}/scan.sh" image "alpine:3" /tmp/jp-out /tmp/jp-cache
assert_contains "refusal names the digest rule" "${OUT}" "not pinned by digest"
assert_status "a missing fs target is refused" 1 "${ACTION}/scan.sh" fs "${HERE}/missing" /tmp/jp-out /tmp/jp-cache
finish

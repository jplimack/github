#!/usr/bin/env bash
# The go preset (go.json): its regex managers match the real lines of a Go repository's Makefile and workflows.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PRESET="${HERE}/../../go.json"

assert_eq 'the preset runs go mod tidy after updates' true "$(jq '.postUpdateOptions | index("gomodTidy") != null' "${PRESET}")"

# capture <manager index> <text> prints the captured datasource, depName and currentValue as one line, or "no match".
capture() {
  local re
  re=$(jq -r --argjson i "$1" '.customManagers[$i].matchStrings[0]' "${PRESET}")
  jq -Rsr --arg re "${re}" '[capture($re)] | if length == 0 then "no match" else .[0] | "\(.datasource) \(.depName) \(.currentValue)" end' <<<"$2"
}

makefile=$'# renovate: datasource=github-releases depName=golangci/golangci-lint\nGOLANGCI_LINT_VERSION ?= v2.15.0\n'
assert_eq 'a Makefile tool version with a marker is read' 'github-releases golangci/golangci-lint v2.15.0' "$(capture 0 "${makefile}")"
makefile=$'# renovate: datasource=go depName=golang.org/x/vuln\nGOVULNCHECK_VERSION := v1.10.0\n'
assert_eq 'the := form is read too' 'go golang.org/x/vuln v1.10.0' "$(capture 0 "${makefile}")"
assert_eq 'a Makefile line without a marker is left alone' 'no match' "$(capture 0 $'GOLANGCI_LINT_VERSION ?= v2.15.0\n')"

workflow='          golangci-lint-version: v2.15.0 # renovate: datasource=github-releases depName=golangci/golangci-lint'
assert_eq 'a go-ci golangci-lint input is read' 'github-releases golangci/golangci-lint v2.15.0' "$(capture 1 "${workflow}")"
workflow='      govulncheck-version: v1.10.0 # renovate: datasource=go depName=golang.org/x/vuln'
assert_eq 'a go-ci govulncheck input is read' 'go golang.org/x/vuln v1.10.0' "$(capture 1 "${workflow}")"
assert_eq 'an input without a marker is left alone' 'no match' "$(capture 1 '      golangci-lint-version: v2.15.0')"

assert_eq 'the Makefile manager only looks at Makefiles' true "$(jq '.customManagers[0].managerFilePatterns | all(test("Makefile|mk"))' "${PRESET}")"
finish

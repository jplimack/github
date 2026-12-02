#!/usr/bin/env bash
# Tests the linter table (lint-tool.sh) and the file selection (lint-files.sh) of the lint workflow.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly TOOL="${HERE}/../../scripts/lint-tool.sh"
readonly FILES="${HERE}/../../scripts/lint-files.sh"

TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

args() { "${TOOL}" args "$@" | tr '\n' ' '; }

echo "plan"
assert_status "plan builds a sorted unique JSON array" 0 "${TOOL}" plan "yamllint, shellcheck,yamllint"
assert_eq "plan output" '["shellcheck","yamllint"]' "${OUT}"
assert_status "empty list is an empty matrix" 0 "${TOOL}" plan ""
assert_eq "empty plan" '[]' "${OUT}"
assert_status "unknown linter is rejected" 1 "${TOOL}" plan "shellcheck,rubocop"
assert_contains "the error names the linter" "${OUT}" "rubocop"

echo "meta"
assert_status "yamllint runs from the chart-testing image" 0 "${TOOL}" meta yamllint
assert_eq "yamllint meta" $'chart-testing\tyamllint\tyes\t1' "${OUT}"
assert_status "gitleaks scans without a file list" 0 "${TOOL}" meta gitleaks
assert_contains "gitleaks takes no files" "${OUT}" $'\tno\t'
assert_status "unknown linter has no meta" 1 "${TOOL}" meta nope

echo "args"
assert_eq "shellcheck default" "-f gcc " "$(args shellcheck .)"
assert_eq "shellcheck with a config" "-f gcc --rcfile ./sc.rc " "$(LINT_CONFIG_SHELLCHECK=sc.rc args shellcheck .)"
assert_eq "yamllint without any config falls back to relaxed" "-f parsable -d relaxed " "$(args yamllint "${TMP}")"
: >"${TMP}/.yamllint"
assert_eq "yamllint keeps the repo's own config" "-f parsable " "$(args yamllint "${TMP}")"
assert_eq "yamllint with a config input" "-f parsable -c ./y.yml " "$(LINT_CONFIG_YAMLLINT=y.yml args yamllint "${TMP}")"
assert_eq "editorconfig-checker config" "-no-color -config ./ec " "$(LINT_CONFIG_EDITORCONFIG_CHECKER=ec args editorconfig-checker .)"
assert_eq "hadolint default" "--no-color " "$(args hadolint .)"
assert_eq "gitleaks history range" "git --no-banner --no-color --redact --verbose --log-opts=a..b . " "$(args gitleaks . a..b)"
assert_eq "gitleaks tree scan" "dir --no-banner --no-color --redact --verbose --config ./g.toml . " "$(LINT_CONFIG_GITLEAKS=g.toml args gitleaks .)"
assert_eq "gitleaks with a range and a config" "git --no-banner --no-color --redact --verbose --config ./g.toml --log-opts=a..b . " "$(LINT_CONFIG_GITLEAKS=g.toml args gitleaks . a..b)"
assert_eq "an empty range is a tree scan, as the workflow passes it outside pull requests" "dir --no-banner --no-color --redact --verbose . " "$(args gitleaks . "")"
# The workflow must hand the range to args as its third argument; a different position once made gitleaks always scan the tree.
# shellcheck disable=SC2016 # the needle is workflow text, not a shell expansionassert_contains "lint.yaml passes the range as the third argument of args" "$(cat "${HERE}/../../.github/workflows/lint.yaml")" 'lint-tool.sh args "$LINTER" "$WORKDIR" "$range"'


echo "gitleaks in a workspace that holds the .jp checkout"
JPDIR="${TMP}/jp"
mkdir -p "${JPDIR}/.jp"
assert_eq "a .jp directory makes gitleaks use a generated config" "dir --no-banner --no-color --redact --verbose --config ./.jp/gitleaks-lint.toml . " "$(args gitleaks "${JPDIR}")"
assert_contains "it extends the gitleaks defaults" "$(cat "${JPDIR}/.jp/gitleaks-lint.toml")" 'useDefault = true'
assert_contains "and allowlists .jp at the workspace root only" "$(cat "${JPDIR}/.jp/gitleaks-lint.toml")" "paths = ['''^\\.jp/''']"
LINT_CONFIG_GITLEAKS=g.toml args gitleaks "${JPDIR}" >/dev/null
assert_contains "the caller's own config is extended, not replaced" "$(cat "${JPDIR}/.jp/gitleaks-lint.toml")" 'path = "/work/g.toml"'
assert_eq "without .jp the caller's config is passed as before" "dir --no-banner --no-color --redact --verbose --config ./g.toml . " "$(LINT_CONFIG_GITLEAKS=g.toml args gitleaks "${TMP}")"

echo "files"
REPO="${TMP}/repo"
mkdir -p "${REPO}/sub" "${REPO}/docs"
git -C "${REPO}" init -q
git -C "${REPO}" config user.email t@example.com
git -C "${REPO}" config user.name t
git -C "${REPO}" config commit.gpgsign false
touch "${REPO}/a.sh" "${REPO}/b.bash" "${REPO}/c.yaml" "${REPO}/d.yml" "${REPO}/Dockerfile" "${REPO}/sub/Dockerfile.dev" "${REPO}/docs/x.md" "${REPO}/e.txt"
git -C "${REPO}" add -A
git -C "${REPO}" commit -q -m base
BASE=$(git -C "${REPO}" rev-parse HEAD)
touch "${REPO}/new.sh" "${REPO}/new.md"
echo changed >"${REPO}/c.yaml"
git -C "${REPO}" rm -q d.yml
git -C "${REPO}" add -A
git -C "${REPO}" commit -q -m change

list() { "${FILES}" "$@" | tr '\n' ' '; }
assert_eq "shellcheck takes shell files" "./a.sh ./b.bash ./new.sh " "$(list shellcheck "${REPO}")"
assert_eq "yamllint takes yaml files" "./c.yaml " "$(list yamllint "${REPO}")"
assert_eq "hadolint takes Dockerfiles at any depth" "./Dockerfile ./sub/Dockerfile.dev " "$(list hadolint "${REPO}")"
assert_eq "markdownlint takes markdown" "./docs/x.md ./new.md " "$(list markdownlint "${REPO}")"
assert_eq "changed-only lists added shell files" "./new.sh " "$(list shellcheck "${REPO}" "${BASE}")"
assert_eq "changed-only lists modified yaml and not the deleted file" "./c.yaml " "$(list yamllint "${REPO}" "${BASE}")"
assert_eq "changed-only with nothing matching is empty" "" "$(list hadolint "${REPO}" "${BASE}")"
assert_eq "a subdirectory is relative to itself" "./Dockerfile.dev " "$(list hadolint "${REPO}/sub")"
assert_status "unknown linter fails" 1 "${FILES}" nope "${REPO}"
finish

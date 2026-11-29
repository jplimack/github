#!/usr/bin/env bash
# Package manager and Node version detection for the node-setup action.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
readonly SETUP="${HERE}/../../.github/actions/node-setup/node-setup.sh"
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"

WORK=$(mktemp -d)
trap 'rm -rf "${WORK}"' EXIT
readonly WORK

# project <name> [files...] makes an empty project directory holding the named files and prints its path.
project() {
  local dir="${WORK}/$1" file
  shift
  mkdir -p "${dir}"
  for file in "$@"; do : >"${dir}/${file}"; done
  echo "${dir}"
}

detect() {
  "${SETUP}" detect "$@"
}

dir=$(project npm-lock package-lock.json)
assert_status 'npm lockfile detects npm' 0 detect "${dir}" auto ''
assert_contains 'npm detected' "${OUT}" 'package-manager=npm'

dir=$(project pnpm-lock pnpm-lock.yaml)
assert_contains 'pnpm lockfile detects pnpm' "$(detect "${dir}" auto '')" 'package-manager=pnpm'

dir=$(project yarn-lock yarn.lock)
assert_contains 'yarn lockfile detects yarn' "$(detect "${dir}" auto '')" 'package-manager=yarn'

dir=$(project none)
assert_contains 'no lockfile falls back to npm' "$(detect "${dir}" auto '')" 'package-manager=npm'

dir=$(project field yarn.lock)
echo '{"packageManager":"pnpm@10.30.1"}' >"${dir}/package.json"
assert_contains 'the packageManager field beats the lockfile' "$(detect "${dir}" auto '')" 'package-manager=pnpm'
assert_contains 'an explicit input beats everything' "$(detect "${dir}" npm '')" 'package-manager=npm'
assert_status 'an unsupported manager is rejected' 1 detect "${dir}" bun ''

dir=$(project nvmrc .nvmrc)
assert_contains '.nvmrc is the version file' "$(detect "${dir}" auto '')" "node-version-file=${dir}/.nvmrc"

dir=$(project engines)
echo '{"engines":{"node":">=22"}}' >"${dir}/package.json"
assert_contains 'engines.node is the version file' "$(detect "${dir}" auto '')" "node-version-file=${dir}/package.json"

dir=$(project bare)
assert_contains 'no hint means the latest LTS' "$(detect "${dir}" auto '')" 'node-version=lts/*'

dir=$(project nvmrc-input .nvmrc)
output=$(detect "${dir}" auto 22)
assert_contains 'the input beats .nvmrc' "${output}" 'node-version=22'
assert_eq 'no version file when the input is set' 'node-version-file=' "$(grep '^node-version-file=' <<<"${output}")"

assert_status 'no subcommand is a usage error' 1 "${SETUP}"

finish

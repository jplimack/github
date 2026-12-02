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

echo "pinned installs"
FAKE_BIN=$(mktemp -d)
cat >"${FAKE_BIN}/npm" <<'FAKE'
#!/usr/bin/env bash
printf 'npm %s\n' "$*" >>"${FAKE_LOG}"
[[ -z ${FAKE_PWD_LOG:-} ]] || pwd -P >>"${FAKE_PWD_LOG}"
FAKE
cat >"${FAKE_BIN}/pnpm" <<'FAKE'
#!/usr/bin/env bash
printf 'pnpm %s\n' "$*" >>"${FAKE_LOG}"
FAKE
chmod +x "${FAKE_BIN}/npm" "${FAKE_BIN}/pnpm"
export FAKE_LOG="${FAKE_BIN}/log"
: >"${FAKE_LOG}"
dir=$(project pnpm-prepare)
echo '{"packageManager":"pnpm@10.30.1"}' >"${dir}/package.json"
mkdir -p "${FAKE_BIN}/tools/pnpm"
assert_status 'prepare pnpm installs the pinned tools with npm ci' 0 env PATH="${FAKE_BIN}:${PATH}" NODE_SETUP_TOOLS_DIR="${FAKE_BIN}/tools" FAKE_PWD_LOG="${FAKE_BIN}/pwd" "${SETUP}" prepare "${dir}" pnpm
assert_eq 'it runs npm ci and nothing else' 'npm ci --ignore-scripts --no-audit --no-fund' "$(cat "${FAKE_LOG}")"
assert_eq 'in the tools directory' "$(cd "${FAKE_BIN}/tools/pnpm" && pwd -P)" "$(cat "${FAKE_BIN}/pwd")"
: >"${FAKE_LOG}"
dir=$(project npm-install package-lock.json)
assert_status 'install uses npm ci when there is a lockfile' 0 env PATH="${FAKE_BIN}:${PATH}" "${SETUP}" install "${dir}" npm
assert_eq 'npm ci is the only npm command' 'npm ci' "$(cat "${FAKE_LOG}")"
dir=$(project npm-nolock)
assert_status 'install without a lockfile fails' 1 env PATH="${FAKE_BIN}:${PATH}" "${SETUP}" install "${dir}" npm
assert_contains 'and says why' "${OUT}" 'package-lock.json is required'
for tool in pnpm corepack; do
  lock="${HERE}/../../.github/actions/node-setup/tools/${tool}/package-lock.json"
  assert_eq "${tool} is pinned by a lockfile with a hash" "node_modules/${tool}" "$(jq -r --arg t "${tool}" '.packages | to_entries[] | select(.key == "node_modules/" + $t and (.value.integrity // "") != "") | .key' "${lock}")"
done
rm -rf "${FAKE_BIN}"

finish

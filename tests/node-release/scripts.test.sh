#!/usr/bin/env bash
# node-release-pack.sh and node-release-publish.sh against fake npm commands.
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PACK="${HERE}/../../scripts/node-release-pack.sh"
readonly PUBLISH="${HERE}/../../scripts/node-release-publish.sh"
WORK=$(mktemp -d)
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

cat >"${WORK}/npm" <<'FAKE'
#!/usr/bin/env bash
printf 'npm %s\n' "$*" >>"${FAKE_LOG}"
if [[ $1 == pack ]]; then echo "tarball" >"$3/pkg-1.0.0.tgz"; fi
if [[ $1 == publish ]]; then printf 'npmrc: %s\n' "$(cat "$4")" >>"${FAKE_LOG}"; fi
FAKE
chmod +x "${WORK}/npm"
export FAKE_LOG="${WORK}/log"
: >"${FAKE_LOG}"

echo "pack"
mkdir "${WORK}/proj"
pack() { (cd "${WORK}/proj" && env OUT_DIR="${WORK}/out" PATH="${WORK}:${PATH}" "$@" "${PACK}"); }
assert_status 'without a pack-command npm pack writes into the out dir' 0 pack
assert_contains 'it ran npm pack with the destination' "$(cat "${FAKE_LOG}")" "npm pack --pack-destination ${WORK}/out"
assert_eq 'and the tarball is there' yes "$([[ -f ${WORK}/out/pkg-1.0.0.tgz ]] && echo yes || echo no)"
rm -rf "${WORK}/out"
assert_status 'a pack-command leaves tarballs in tarball-dir, which are copied' 0 pack PACK_COMMAND='mkdir -p built && echo a >built/a-1.tgz && echo b >built/b-1.tgz && echo x >built/ignored.txt' TARBALL_DIR=built
assert_eq 'both tarballs and nothing else were copied' 'a-1.tgz b-1.tgz' "$(find "${WORK}/out" -type f -exec basename {} \; | sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq 'the copy is byte for byte' b "$(cat "${WORK}/out/b-1.tgz")"
assert_contains 'the digests are logged' "${OUT}" 'packed: '
rm -rf "${WORK}/out"
assert_status 'the default tarball-dir is dist' 0 pack PACK_COMMAND='mkdir -p dist && echo a >dist/a-1.tgz'
assert_status 'a pack-command that leaves no tarball fails' 1 pack PACK_COMMAND='mkdir -p empty' TARBALL_DIR=empty
assert_contains 'and says where it looked' "${OUT}" 'left no *.tgz in empty'
assert_status 'a failing pack-command fails with its own exit code' 4 pack PACK_COMMAND='exit 4'
assert_status 'OUT_DIR is required' 1 env -u OUT_DIR "${PACK}"

echo "publish"
mkdir "${WORK}/dist"
echo a >"${WORK}/dist/a-1.tgz"
echo b >"${WORK}/dist/b-1.tgz"
publish() { env DIST="${WORK}/dist" REGISTRY=https://npm.pkg.github.com NPM_BIN="${WORK}/npm" RUNNER_TEMP="${WORK}" "$@" "${PUBLISH}"; }
: >"${FAKE_LOG}"
assert_status 'every tarball is published' 0 publish ACCESS= PROVENANCE=false NODE_AUTH_TOKEN=tok
log=$(cat "${FAKE_LOG}")
assert_eq 'two publishes' 2 "$(grep -c '^npm publish' <<<"${log}")"
assert_contains 'the signed file itself is published' "${log}" "npm publish ${WORK}/dist/a-1.tgz --userconfig"
assert_contains 'the registry is explicit' "${log}" '--registry https://npm.pkg.github.com'
assert_eq 'no provenance and no access flag for GitHub Packages' 0 "$(grep -cE -- '--provenance|--access' <<<"${log}")"
# shellcheck disable=SC2016 # npm, not the shell, expands the variable
assert_contains 'the token is read from the environment, not written' "${log}" 'npmrc: //npm.pkg.github.com/:_authToken=${NODE_AUTH_TOKEN}'
: >"${FAKE_LOG}"
assert_status 'npm provenance and access are passed when asked for' 0 publish ACCESS=public PROVENANCE=true NODE_AUTH_TOKEN=
assert_contains 'provenance' "$(cat "${FAKE_LOG}")" '--provenance'
assert_contains 'access' "$(cat "${FAKE_LOG}")" '--access public'
assert_contains 'without a token the npmrc is empty' "$(cat "${FAKE_LOG}")" 'npmrc: '
assert_eq 'and holds no token line' 0 "$(grep -c '_authToken' "${FAKE_LOG}" || true)"
mkdir "${WORK}/empty"
assert_status 'an empty dist fails' 1 env DIST="${WORK}/empty" REGISTRY=https://r NPM_BIN="${WORK}/npm" "${PUBLISH}"
assert_status 'the registry is required' 1 env -u REGISTRY DIST="${WORK}/dist" "${PUBLISH}"
finish

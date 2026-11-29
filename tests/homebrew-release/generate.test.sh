#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly GEN="${HERE}/../../scripts/homebrew-generate.sh"
readonly STRATEGY="${HERE}/../../templates/homebrew/private_strategy.rb"
readonly SHA=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
readonly SHB=fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

common=(--name my-app --version 1.2.3 --desc "A test app" --homepage https://example.test --license MIT)
arm="macos-arm64=https://example.test/app_arm.tgz=${SHA}"
intel="macos-amd64=https://example.test/app_intel.tgz=${SHB}"
lin="linux-amd64=https://example.test/app_linux.tgz=${SHA}"

# ruby_ok <file> succeeds when ruby is absent or the file is valid Ruby.
ruby_ok() { ! command -v ruby >/dev/null 2>&1 || ruby -c "$1" >/dev/null 2>&1; }

assert_status "a formula for three platforms" 0 "${GEN}" --type formula "${common[@]}" --asset "${arm}" --asset "${intel}" --asset "${lin}"
printf '%s\n' "${OUT}" >"${TMP}/formula.rb"
assert_contains "class name from the dashed name" "${OUT}" "class MyApp < Formula"
assert_contains "the macOS arm block" "${OUT}" $'on_arm do\n      url "https://example.test/app_arm.tgz"'
assert_contains "the macOS intel digest" "${OUT}" "sha256 \"${SHB}\""
assert_contains "a linux block" "${OUT}" "on_linux do"
assert_contains "the install step" "${OUT}" 'bin.install "my-app"'
assert_contains "the default test" "${OUT}" 'system "#{bin}/my-app", "--version"'
assert_eq "a public formula needs no strategy" no "$([[ ${OUT} == *GitHubPrivate* ]] && echo yes || echo no)"
assert_eq "the formula is valid Ruby" yes "$(ruby_ok "${TMP}/formula.rb" && echo yes || echo no)"

assert_status "a private formula uses the tap's strategy" 0 "${GEN}" --type formula "${common[@]}" --asset "${arm}" --private
printf '%s\n' "${OUT}" >"${TMP}/private.rb"
assert_contains "it requires the strategy file" "${OUT}" 'require_relative "../lib/private_strategy"'
assert_contains "it uses the release strategy" "${OUT}" "using: GitHubPrivateRepositoryReleaseDownloadStrategy"
assert_eq "the private formula is valid Ruby" yes "$(ruby_ok "${TMP}/private.rb" && echo yes || echo no)"
assert_eq "the strategy template is valid Ruby" yes "$(ruby_ok "${STRATEGY}" && echo yes || echo no)"

assert_status "a cask with an app" 0 "${GEN}" --type cask "${common[@]}" --asset "${arm}" --asset "${intel}" --app "My App.app"
printf '%s\n' "${OUT}" >"${TMP}/cask.rb"
assert_contains "cask header" "${OUT}" 'cask "my-app" do'
assert_contains "the app artifact" "${OUT}" 'app "My App.app"'
assert_contains "arch blocks" "${OUT}" $'on_intel do\n    sha256 "'"${SHB}"'"'
assert_eq "the cask is valid Ruby" yes "$(ruby_ok "${TMP}/cask.rb" && echo yes || echo no)"
assert_status "a cask with a binary" 0 "${GEN}" --type cask "${common[@]}" --asset "${arm}" --binary tool
assert_contains "the binary artifact" "${OUT}" 'binary "tool"'
assert_status "a private cask sends the token as a header" 0 "${GEN}" --type cask "${common[@]}" --asset "${arm}" --private
printf '%s\n' "${OUT}" >"${TMP}/pcask.rb"
assert_contains "authorization header" "${OUT}" 'Authorization: Bearer #{ENV.fetch("HOMEBREW_GITHUB_API_TOKEN")}'
assert_eq "the private cask is valid Ruby" yes "$(ruby_ok "${TMP}/pcask.rb" && echo yes || echo no)"

assert_status "a cask refuses linux assets" 1 "${GEN}" --type cask "${common[@]}" --asset "${lin}"
assert_status "an unknown platform is refused" 1 "${GEN}" --type formula "${common[@]}" --asset "beos=https://x.test/a=${SHA}"
assert_status "an http url is refused" 1 "${GEN}" --type formula "${common[@]}" --asset "macos-arm64=http://x.test/a=${SHA}"
assert_status "a short digest is refused" 1 "${GEN}" --type formula "${common[@]}" --asset "macos-arm64=https://x.test/a=abc"
assert_status "an uppercase name is refused" 1 "${GEN}" --type formula --name MyApp --version 1 --desc d --homepage https://x.test --license MIT --asset "${arm}"
assert_status "a quote in the description is refused" 1 "${GEN}" --type formula --name a --version 1 --desc 'a "b"' --homepage https://x.test --license MIT --asset "${arm}"
assert_status "no asset is an error" 1 "${GEN}" --type formula "${common[@]}"
assert_status "a missing type is a usage error" 2 "${GEN}" "${common[@]}" --asset "${arm}"
finish

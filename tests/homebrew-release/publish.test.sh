#!/usr/bin/env bash
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
readonly HERE
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
readonly PUBLISH="${HERE}/../../scripts/homebrew-publish.sh"
TMP=$(mktemp -d)
readonly TMP
trap 'rm -rf "${TMP}"' EXIT

# A bare tap with one commit on main.
git init -q --bare -b main "${TMP}/tap.git"
git init -q -b main "${TMP}/seed"
(cd "${TMP}/seed" && git config user.name t && git config user.email t@example.com && echo "# tap" >README.md && git add . && git commit -q -m init && git remote add origin "${TMP}/tap.git" && git push -q origin main)
printf 'class MyApp < Formula\nend\n' >"${TMP}/my-app.rb"
printf 'cask "my-app" do\nend\n' >"${TMP}/cask.rb"
echo "# strategy" >"${TMP}/strategy.rb"
export GIT_AUTHOR_NAME=bot GIT_AUTHOR_EMAIL=bot@example.com
show() { git --git-dir="${TMP}/tap.git" show "$1" 2>/dev/null; }

assert_status "a formula is pushed to the default branch" 0 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind formula --name my-app --version 1.0.0 --workdir "${TMP}/w1"
assert_contains "reports it pushed" "${OUT}" "result=pushed"
assert_eq "the formula is in Formula/" "class MyApp < Formula" "$(show main:Formula/my-app.rb | head -1)"
assert_eq "the commit message names the version" "my-app 1.0.0" "$(git --git-dir="${TMP}/tap.git" log -1 --format=%s main)"

assert_status "publishing the same file again changes nothing" 0 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind formula --name my-app --version 1.0.0 --workdir "${TMP}/w2"
assert_contains "reports unchanged" "${OUT}" "result=unchanged"
assert_eq "no new commit" 2 "$(git --git-dir="${TMP}/tap.git" rev-list --count main)"

assert_status "a cask goes to Casks/" 0 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/cask.rb" --kind cask --name my-app --version 1.0.0 --workdir "${TMP}/w3"
assert_eq "the cask is in Casks/" 'cask "my-app" do' "$(show main:Casks/my-app.rb | head -1)"

assert_status "a private formula also installs the strategy" 0 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind formula --name my-app --version 1.0.1 --private --strategy "${TMP}/strategy.rb" --workdir "${TMP}/w4"
assert_eq "lib/private_strategy.rb is in the tap" "# strategy" "$(show main:lib/private_strategy.rb)"

printf 'class MyApp < Formula\n  desc "changed"\nend\n' >"${TMP}/my-app.rb"
assert_status "pr mode pushes a branch and leaves the default branch alone" 0 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind formula --name my-app --version 1.1.0 --mode pr --workdir "${TMP}/w5"
assert_contains "names the branch" "${OUT}" "branch=my-app-1.1.0"
assert_contains "names the base" "${OUT}" "base=main"
assert_eq "the branch carries the change" '  desc "changed"' "$(show my-app-1.1.0:Formula/my-app.rb | sed -n 2p)"
assert_eq "main is unchanged" "class MyApp < Formula" "$(show main:Formula/my-app.rb | head -1)"
assert_eq "main did not get the new desc" "" "$(show main:Formula/my-app.rb | grep -c changed | grep -v '^0$' || true)"

assert_status "a missing file is an error" 1 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/none.rb" --kind formula --name x --version 1
assert_status "a bad kind is an error" 1 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind other --name x --version 1
assert_status "a bad mode is an error" 1 "${PUBLISH}" --tap-url "file://${TMP}/tap.git" --file "${TMP}/my-app.rb" --kind formula --name x --version 1 --mode merge
assert_status "missing arguments are a usage error" 2 "${PUBLISH}" --tap-url x
finish

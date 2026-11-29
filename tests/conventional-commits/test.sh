#!/usr/bin/env bash
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=../lib.sh
. "${HERE}/../lib.sh"
script="${HERE}/../../scripts/validate-commits.sh"

# msg <name> <want valid|invalid> <want class> <message> [problem substring]
msg() {
  local name=$1 want=$2 class=$3 message=$4 needle=${5:-} status=0 out
  out=$("${script}" message <<<"${message}" 2>&1) || status=$?
  if [[ ${want} == valid ]]; then assert_eq "${name}: valid" 0 "${status}"; else assert_eq "${name}: invalid" 1 "${status}"; fi
  assert_contains "${name}: class" "${out}" "class: ${class}"
  [[ -z ${needle} ]] || assert_contains "${name}: reason" "${out}" "${needle}"
}

msg "feat" valid feat 'feat: add go-ci'
msg "fix is other" valid other 'fix: handle nil'
msg "scope" valid feat 'feat(go-ci): add input'
msg "multiple scopes" valid other 'fix(a,b): x'
msg "bang marker" valid breaking 'feat!: drop input'
msg "bang with scope" valid breaking 'fix(go-ci)!: rename'
msg "BREAKING CHANGE footer" valid breaking $'fix: x\n\nBREAKING CHANGE: removed input'
msg "BREAKING-CHANGE footer" valid breaking $'fix: x\n\nBody text\n\nBREAKING-CHANGE: removed input'
msg "hidden type" valid other 'chore: bump'
msg "lowercase breaking footer" invalid other $'fix: x\n\nbreaking change: y' 'must be uppercase'
msg "Release-As semver" valid other $'fix: x\n\nRelease-As: 2.0.0'
msg "Release-As prerelease" valid other $'fix: x\n\nRelease-As: 2.0.0-rc.1'
msg "Release-As with v" invalid other $'fix: x\n\nRelease-As: v2.0.0' 'not a semantic version'
msg "Release-As junk" invalid other $'fix: x\n\nRelease-As: soon' 'not a semantic version'
msg "fixup" invalid ignored 'fixup! feat: x' 'autosquash'
msg "squash" invalid ignored 'squash! feat: x' 'autosquash'
msg "no type" invalid ignored 'add thing' 'subject is not'
msg "Git revert default" invalid ignored 'Revert "feat: x"' 'subject is not'
msg "unknown type" invalid other 'feature: x' 'unknown type'
msg "capitalised type" invalid other 'Feat: x' 'lowercase'
msg "empty description" invalid feat 'feat: ' 'description is empty'
msg "empty after colon" invalid feat 'feat:' 'description is empty'
msg "no space" invalid feat 'feat:x' 'missing space'
msg "empty scope" invalid feat 'feat(): x' 'scope is empty'
msg "space before scope" invalid ignored 'feat (x): y' 'subject is not'

# --- pull request mode against a throwaway repository ---
work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT
cd "${work}"
git init -q -b main repo
cd repo
git config user.name test && git config user.email test@example.com
git commit -q --allow-empty -m 'feat: seed'
printf '{".": "1.2.3"}\n' >.release-please-manifest.json
git add . && git commit -q -m 'chore: manifest'
base=$(git rev-parse HEAD)
cfg="${work}/config.json"
jq -n '{"changelog-sections":[{"type":"feat","section":"F"},{"type":"fix","section":"X"},{"type":"chore","section":"M","hidden":true},{"type":"ci","section":"C","hidden":true}]}' >"${cfg}"

# run <name> <want status> <method> <title> ; head is the current HEAD
run() {
  local name=$1 want=$2 method=$3 title=$4
  assert_status "${name}" "${want}" "${script}" check --base "${base}" --head HEAD --merge-method "${method}" \
    --title "${title}" --config "${cfg}" --report "${work}/report.md" --output "${work}/out.txt"
  REPORT=$(cat "${work}/report.md")
  OUTPUT=$(cat "${work}/out.txt")
  rm -f "${work}/out.txt"
}

git commit -q --allow-empty -m 'fix: patch thing'
git commit -q --allow-empty -m 'feat(x): add thing'
run "valid feat and fix" 0 both 'feat: add thing'
assert_contains "minor from 1.2.3" "${REPORT}" "minor bump, 1.2.3 to 1.3.0"
assert_contains "output bump" "${OUTPUT}" "bump=minor"
assert_contains "output next" "${OUTPUT}" "next-version=1.3.0"
assert_contains "status passed" "${REPORT}" "Conventional commits: passed"

git commit -q --allow-empty -m 'oops not conventional'
git commit -q --allow-empty -m 'fixup! fix: patch thing'
run "bad commits fail" 1 rebase 'whatever'
assert_contains "table names the bad subject" "${REPORT}" 'oops not conventional'
assert_contains "fix names git rebase" "${REPORT}" 'git rebase -i origin/main'
assert_contains "title ignored for rebase" "${REPORT}" 'rebase merge'
run "bad commits ignored when squash is the only method" 0 squash 'feat: add thing'
assert_contains "squash predicts from the title" "${REPORT}" 'squash merge'
run "bad title fails squash" 1 squash 'add thing'
assert_contains "title problem shown" "${REPORT}" '| PR title |'
run "both methods fail on a bad commit even with a good title" 1 both 'feat: ok'

git reset -q --hard "${base}"
git commit -q --allow-empty -m 'chore: tidy'
git commit -q --allow-empty -m 'ci: tweak'
run "hidden types only" 0 rebase 'chore: x'
assert_contains "no release" "${REPORT}" 'no release'
assert_contains "output none" "${OUTPUT}" 'bump=none'

git commit -q --allow-empty -m 'chore!: remove thing'
run "breaking hidden type releases" 0 rebase 'x'
assert_contains "major" "${REPORT}" 'major bump, 1.2.3 to 2.0.0'

git reset -q --hard "${base}"
git commit -q --allow-empty -m 'fix: a' -m 'Release-As: 3.0.0'
run "Release-As forces the version" 0 rebase 'x'
assert_contains "release-as" "${REPORT}" 'release 3.0.0'

# merge commits are ignored
git reset -q --hard "${base}"
git checkout -q -b side
git commit -q --allow-empty -m 'fix: side'
git checkout -q main
git commit -q --allow-empty -m 'fix: main'
git merge -q --no-ff side -m 'Merge branch side'
run "merge commits are skipped" 0 rebase 'x'
assert_contains "merge not listed" "${REPORT}" 'Checked 2 commits'

# pre-major flags and tag fallback
git reset -q --hard "${base}"
git rm -q .release-please-manifest.json
git commit -q -m 'chore: drop manifest'
git tag v0.3.0
base=$(git rev-parse HEAD)
git commit -q --allow-empty -m 'feat: new'
jq '. + {"bump-minor-pre-major": true, "bump-patch-for-minor-pre-major": true}' "${cfg}" >"${cfg}.new" && mv "${cfg}.new" "${cfg}"
run "pre-major feat bumps patch" 0 rebase 'x'
assert_contains "latest from tag" "${REPORT}" 'patch bump, 0.3.0 to 0.3.1'
git commit -q --allow-empty -m 'feat!: break'
run "pre-major breaking bumps minor" 0 rebase 'x'
assert_contains "minor pre-major" "${REPORT}" 'minor bump, 0.3.0 to 0.4.0'

assert_status "missing base is a usage error" 1 "${script}" check
assert_status "bad merge method is rejected" 1 "${script}" check --base a --head b --merge-method nope
finish

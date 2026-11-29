#!/usr/bin/env bash
# Tests for scripts/pr-labels.sh against throwaway git repos.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib.sh
source "${HERE}/../lib.sh"
readonly LABELS="${HERE}/../../scripts/pr-labels.sh"
readonly DEFAULT_AREAS="${HERE}/../../config/pr-areas.tsv"

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
TMP=$(mktemp -d)
trap 'rm -rf "${TMP}"' EXIT

REPO="${TMP}/repo"
git init -q -b main "${REPO}"
cd "${REPO}"
echo base >README.txt
git add -A
git commit -q -m base
BASE=$(git rev-parse HEAD)

# begin starts a fresh PR branch from the base commit; finish commits with the given message.
begin() {
  git checkout -q -f -B pr "${BASE}"
  git clean -fdq
}
finish_pr() {
  git add -A
  if [[ -n ${2:-} ]]; then
    git commit -q -m "${1:-chore: change}" -m "$2"
  else
    git commit -q -m "${1:-chore: change}"
  fi
}
lines() { seq 1 "$1"; }
compute() { "${LABELS}" compute --base "${BASE}" --head pr "$@"; }
has() { # name labels label
  assert_contains "$1" $'\n'"$2"$'\n' $'\n'"$3"$'\n'
}
lacks() { # name labels label
  if [[ $'\n'"$2"$'\n' == *$'\n'"$3"$'\n'* ]]; then bad "$1 ('$3' present in '$2')"; else ok "$1"; fi
}

# Size boundaries: below a threshold is the smaller size, at the threshold is the next one.
size_of() {
  begin
  lines "$1" >data.txt
  finish_pr
  compute | grep '^size/'
}
assert_eq "49 lines is XS" size/XS "$(size_of 49)"
assert_eq "50 lines is S" size/S "$(size_of 50)"
assert_eq "249 lines is S" size/S "$(size_of 249)"
assert_eq "250 lines is M" size/M "$(size_of 250)"
assert_eq "999 lines is M" size/M "$(size_of 999)"
assert_eq "1000 lines is L" size/L "$(size_of 1000)"
assert_eq "2499 lines is L" size/L "$(size_of 2499)"
assert_eq "2500 lines is XL" size/XL "$(size_of 2500)"

begin
lines 10 >data.txt
lines 9000 >package-lock.json
lines 3000 >gen.pb.go
finish_pr
assert_eq "lockfiles and generated files do not count" size/XS "$(compute | grep '^size/')"
assert_eq "extra exclude globs are applied" size/XS "$(compute --exclude 'big/*' | grep '^size/')"

begin
mkdir big
lines 400 >big/data.txt
finish_pr
assert_eq "without the exclude the file counts" size/M "$(compute | grep '^size/')"
assert_eq "an exclude glob removes it from the size" size/XS "$(compute --exclude 'big/*' | grep '^size/')"
assert_eq "thresholds are configurable" size/XL "$(compute --size-xs 1 --size-s 2 --size-m 3 --size-l 4 | grep '^size/')"

# Areas
begin
mkdir docs
lines 3 >docs/guide.md
lines 3 >main.go
lines 3 >main_test.go
finish_pr
out=$(compute --areas "${DEFAULT_AREAS}")
has "docs files get area/docs" "${out}" area/docs
has "go files get area/go" "${out}" area/go
has "test files get area/tests" "${out}" area/tests
lacks "untouched areas are absent" "${out}" area/infra
assert_eq "an area is listed once" 1 "$(grep -c '^area/docs$' <<<"${out}")"
lacks "no areas file means no area labels" "$(compute --areas "${TMP}/missing.tsv")" area/docs
printf '# comment\n\nmine\tmain.go\n' >"${TMP}/custom.tsv"
assert_eq "a caller map replaces the default" "area/mine" "$(compute --areas "${TMP}/custom.tsv" | grep '^area/')"

# Complexity
begin
lines 3 >data.txt
finish_pr
has "one small file is low" "$(compute)" complexity/low

begin
mkdir -p .github/workflows
printf 'name: x\non: push\njobs: {}\n' >.github/workflows/x.yaml
finish_pr
has "a workflow change alone is medium" "$(compute)" complexity/medium

begin
mkdir -p .github/workflows
printf 'name: x\non: push\npermissions:\n  contents: write\njobs: {}\n' >.github/workflows/x.yaml
lines 3 >go.mod
finish_pr
has "workflow, permissions and a dependency change is medium" "$(compute)" complexity/medium

begin
mkdir -p .github/workflows
printf 'name: x\non: push\npermissions:\n  contents: write\njobs: {}\n' >.github/workflows/x.yaml
lines 3 >go.mod
finish_pr "ci!: widen permissions"
has "the same change with a breaking marker is high" "$(compute)" complexity/high

begin
lines 3 >go.mod
finish_pr
has "a dependency change alone is low" "$(compute)" complexity/low

begin
lines 150 >main.go
finish_pr
has "150 untested code lines is medium" "$(compute)" complexity/medium

begin
lines 150 >main.go
lines 100 >main_test.go
finish_pr
has "well tested code stays low" "$(compute)" complexity/low

begin
lines 500 >main.go
lines 50 >main_test.go
finish_pr
has "thinly tested code adds a point but stays low" "$(compute)" complexity/low

begin
for i in $(seq 1 12); do
  mkdir -p "d$i"
  echo x >"d$i/f.txt"
done
finish_pr
has "12 directories is medium" "$(compute)" complexity/medium

begin
for i in $(seq 1 12); do
  mkdir -p "d$i"
  echo x >"d$i/f.txt"
done
lines 150 >main.go
finish_pr "feat!: drop the old api"
has "many dirs, untested code and a breaking commit is high" "$(compute)" complexity/high

begin
lines 3 >data.txt
finish_pr "feat: new thing" "BREAKING CHANGE: removes the flag"
has "a BREAKING CHANGE footer is medium" "$(compute)" complexity/medium

# Optional labels
begin
echo a >a.txt
finish_pr "feat(api): add a"
echo b >b.txt
finish_pr "fix!: repair b"
echo c >c.txt
finish_pr "not conventional"
default=$(compute)
lacks "type labels are off by default" "${default}" type/feat
lacks "breaking is off by default" "${default}" breaking
extras=$(compute --types --breaking)
has "feat commits give type/feat" "${extras}" type/feat
has "fix commits give type/fix" "${extras}" type/fix
assert_eq "non-conventional subjects add no type" 2 "$(grep -c '^type/' <<<"${extras}")"
has "a ! marker gives breaking" "${extras}" breaking

assert_status "compute needs both refs" 1 "${LABELS}" compute --base "${BASE}"
assert_status "unknown command is a usage error" 1 "${LABELS}" bogus

# Label diffing
printf 'size/S\nbug\narea/go\nhelp wanted\n' >"${TMP}/current"
printf 'size/M\narea/go\narea/docs\n' >"${TMP}/desired"
d=$("${LABELS}" diff --current "${TMP}/current" --desired "${TMP}/desired" --managed "size/ complexity/ area/ type/")
has "a new label is added" "${d}" +size/M
has "another new label is added" "${d}" +area/docs
has "a stale managed label is removed" "${d}" -size/S
lacks "an existing desired label is not re-added" "${d}" +area/go
lacks "unmanaged labels are never removed" "${d}" -bug
lacks "unmanaged labels with spaces are never removed" "${d}" "-help wanted"
d=$("${LABELS}" diff --current "${TMP}/desired" --desired "${TMP}/desired" --managed "size/ area/")
assert_eq "no change gives an empty diff" "" "${d}"
d=$("${LABELS}" diff --current "${TMP}/current" --desired "${TMP}/desired" --managed "size/")
lacks "a prefix that is not managed is left alone" "${d}" -area/go
printf 'breaking\n' >"${TMP}/current"
: >"${TMP}/none"
assert_eq "breaking is never removed" "" "$("${LABELS}" diff --current "${TMP}/current" --desired "${TMP}/none" --managed "size/")"

assert_eq "size/XS is green" 2da44e "$("${LABELS}" color size/XS)"
assert_eq "area labels are blue" 0969da "$("${LABELS}" color area/go)"
assert_eq "unknown labels get a neutral color" ededed "$("${LABELS}" color whatever)"

finish

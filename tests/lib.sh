#!/usr/bin/env bash
# Minimal assertion helpers for the shell tests. Source it, call assert_* and finish.
FAILS=0
TESTS=0
OUT=''

ok() {
  TESTS=$((TESTS + 1))
  printf '  ok   %s\n' "$1"
}

bad() {
  TESTS=$((TESTS + 1))
  FAILS=$((FAILS + 1))
  printf '  FAIL %s\n' "$1"
}

assert_eq() { # name expected actual
  if [[ $2 == "$3" ]]; then ok "$1"; else bad "$1 (expected '$2', got '$3')"; fi
}

# assert_status name expected_status cmd...   (stdout and stderr land in OUT)
assert_status() {
  local name=$1 want=$2 got=0
  shift 2
  OUT=$("$@" 2>&1) || got=$?
  if [[ ${got} -eq ${want} ]]; then ok "${name}"; else bad "${name} (expected exit ${want}, got ${got}: ${OUT})"; fi
}

assert_contains() { # name haystack needle
  if [[ $2 == *"$3"* ]]; then ok "$1"; else bad "$1 ('$3' not in '$2')"; fi
}

# step_block workflow name: the lines of the first step named name, up to the next step or job.
step_block() {
  awk -v want="- name: $2" '
    { line = $0; sub(/^ +/, "", line) }
    found && (line ~ /^- / || $0 ~ /^  [^ ]/) { exit }
    line == want { found = 1 }
    found { print line }
  ' "$1"
}

# step_order workflow first second: succeeds when a line containing first comes before one containing second.
step_order() {
  local a b
  a=$(grep -n -m1 -F -- "$2" "$1" | cut -d: -f1)
  b=$(grep -n -m1 -F -- "$3" "$1" | cut -d: -f1)
  [[ -n ${a} && -n ${b} && ${a} -lt ${b} ]]
}

# assert_setup_step workflow before_marker build_marker: the Setup step runs setup-command with errexit
# and pipefail, only when the input is set, after before_marker and before build_marker.
assert_setup_step() {
  local block run
  block=$(step_block "$1" Setup)
  assert_contains "$(basename "$1"): the setup step runs only when setup-command is set" "${block}" "if: inputs.setup-command != ''"
  run=$(sed -n 's/^run: //p' <<<"${block}")
  # shellcheck disable=SC2016 # the expected value is workflow text, not a shell expansion
  assert_eq "$(basename "$1"): the setup step runs the command under errexit and pipefail" 'bash -euo pipefail -c "$SETUP_COMMAND"' "${run}"
  assert_status "$(basename "$1"): a command that succeeds passes" 0 env SETUP_COMMAND='true' bash -c "${run}"
  assert_status "$(basename "$1"): a failure in the middle of the command fails the step" 1 env SETUP_COMMAND='false; true' bash -c "${run}"
  assert_status "$(basename "$1"): a failure inside a pipeline fails the step" 1 env SETUP_COMMAND='false | true' bash -c "${run}"
  assert_status "$(basename "$1"): setup comes after ${2}" 0 step_order "$1" "$2" '- name: Setup'
  assert_status "$(basename "$1"): setup comes before ${3}" 0 step_order "$1" '- name: Setup' "$3"
}

finish() {
  printf '%s: %d tests, %d failed\n' "$(basename "$0")" "${TESTS}" "${FAILS}"
  [[ ${FAILS} -eq 0 ]]
}

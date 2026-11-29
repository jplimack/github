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

finish() {
  printf '%s: %d tests, %d failed\n' "$(basename "$0")" "${TESTS}" "${FAILS}"
  [[ ${FAILS} -eq 0 ]]
}

#!/usr/bin/env bash
# Runs the program and checks its output.
set -euo pipefail

out=$(go run .)
[[ ${out} == "${E2E_EXPECT:-3}" ]] || {
  echo "unexpected output: ${out}" >&2
  exit 1
}

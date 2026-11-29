#!/usr/bin/env bash
# Builds the program, runs it and checks its output.
set -euo pipefail

npm run build --silent
out=$(node dist/index.js)
[[ ${out} == "${E2E_EXPECT:-3}" ]] || {
  echo "unexpected output: ${out}" >&2
  exit 1
}

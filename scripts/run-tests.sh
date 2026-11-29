#!/usr/bin/env bash
# Run every tests/**/*test.sh and fail if any of them fails.
set -euo pipefail

main() {
  local status=0 test_file
  while IFS= read -r test_file; do
    echo "== ${test_file}"
    bash "${test_file}" || status=1
  done < <(find tests -name '*test.sh' | sort)
  return "${status}"
}

main "$@"

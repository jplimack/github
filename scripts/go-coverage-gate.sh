#!/usr/bin/env bash
# Enforce per-package coverage minimums on a Go coverage profile.
#   go-coverage-gate.sh <profile> <module-path> <rules>
# <rules> is one rule per line, `<package regexp>=<percent>`. The regexp (extended, anchored on both ends)
# is matched against each package directory relative to the module root (`.` for the root package, for
# example `pkg/retry|internal/(core|store)`). Every package that matches must reach the percentage by itself;
# a package with no statements is skipped, and a rule that matches no package fails, so a typo cannot pass.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
readonly HERE
# shellcheck source=ci-lib.sh
source "${HERE}/ci-lib.sh"

# package_coverage prints "<package dir> <statements> <covered>" per package of the profile.
package_coverage() {
  awk -v mod="$2" '
    NR == 1 && /^mode:/ { next }
    {
      split($1, loc, ":")
      file = loc[1]
      sub("^" mod "/?", "", file)
      n = split(file, parts, "/")
      dir = "."
      if (n > 1) { dir = parts[1]; for (i = 2; i < n; i++) dir = dir "/" parts[i] }
      stmts[dir] += $2
      if ($3 > 0) covered[dir] += $2
    }
    END { for (d in stmts) printf "%s %d %d\n", d, stmts[d], covered[d] }' "$1" | sort
}

main() {
  if [[ $# -ne 3 ]]; then
    echo 'usage: go-coverage-gate.sh <profile> <module-path> <rules>' >&2
    return 1
  fi
  local profile=$1 module=$2 rules=$3 line regex min pkgs status=0 matched dir stmts covered pct
  [[ -f ${profile} ]] || die "coverage profile ${profile} not found"
  pkgs=$(package_coverage "${profile}" "${module}")

  while IFS= read -r line; do
    [[ -z ${line} ]] && continue
    [[ ${line} == *=* ]] || die "coverage-package-min line '${line}' is not <regexp>=<percent>"
    regex=${line%=*}
    min=${line##*=}
    [[ ${min} =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "coverage-package-min line '${line}' has no numeric percent"
    matched=0
    while read -r dir stmts covered; do
      [[ -n ${dir} ]] || continue
      grep -Eq "^(${regex})\$" <<<"${dir}" || continue
      matched=$((matched + 1))
      [[ ${stmts} -gt 0 ]] || continue
      pct=$(awk -v c="${covered}" -v s="${stmts}" 'BEGIN { printf "%.1f", c * 100 / s }')
      if awk -v p="${pct}" -v m="${min}" 'BEGIN { exit !(p + 0 < m + 0) }'; then
        echo "coverage ${dir}: ${pct}% is below ${min}%" >&2
        status=1
      else
        echo "coverage ${dir}: ${pct}% (minimum ${min}%)"
      fi
    done <<<"${pkgs}"
    if [[ ${matched} -eq 0 ]]; then
      echo "error: coverage-package-min rule '${regex}' matches no package in the profile" >&2
      status=1
    fi
  done <<<"${rules}"
  return "${status}"
}

main "$@"

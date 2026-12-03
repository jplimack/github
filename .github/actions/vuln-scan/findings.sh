#!/usr/bin/env bash
# Print a markdown table of every finding in a Trivy JSON report at or above the threshold:
# target, severity, id, package, installed, fixed, title (cut at 80 characters).
set -euo pipefail

readonly SEVERITIES='["UNKNOWN","LOW","MEDIUM","HIGH","CRITICAL"]'

main() {
  if [[ $# -ne 2 ]]; then
    echo 'usage: findings.sh <trivy.json> <UNKNOWN|LOW|MEDIUM|HIGH|CRITICAL>' >&2
    return 1
  fi
  local report=$1 threshold=$2
  [[ -f ${report} ]] || { echo "error: ${report} not found" >&2; return 1; }
  jq -r --argjson order "${SEVERITIES}" --arg threshold "${threshold}" '
    def cell: (. // "") | tostring | gsub("[\\r\\n]+"; " ") | gsub("\\|"; "\\|");
    def cut: if length > 80 then .[0:77] + "..." else . end;
    ($order | index($threshold)) as $min
    | [.Results[]? | .Target as $t | .Vulnerabilities[]?
        | select(.Severity as $s | ($order | index($s)) >= $min) | {t: $t} + .]
    | sort_by(.Severity as $s | -($order | index($s)))
    | "| Target | Severity | ID | Package | Installed | Fixed | Title |",
      "|---|---|---|---|---|---|---|",
      (.[] | "| \(.t | cell) | \(.Severity | cell) | \(.VulnerabilityID | cell) | \(.PkgName | cell) | \(.InstalledVersion | cell) | \(.FixedVersion | cell) | \((.Title // "" | cell) | cut) |")
  ' "${report}"
}

main "$@"

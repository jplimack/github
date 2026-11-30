#!/usr/bin/env bash
# Turn `go test -json` output into a readable job summary and inline error annotations.
#   go-test-summary.sh summary <test.json>                 markdown: totals, per-package table, failures, slowest tests
#   go-test-summary.sh annotations <test.json> <module-dir> [repo-prefix]   GitHub ::error commands, one per failing file:line
# module-dir holds go.mod. repo-prefix is where that directory sits in the repository (default: module-dir itself,
# for a repo-relative path); annotation paths are made repo-relative from it. Lines that are not JSON are ignored.
set -euo pipefail

readonly MAX_OUTPUT_LINES=60
readonly SLOWEST=5
readonly SLOW_THRESHOLD=0.05

usage() {
  sed -n '2,7p' "${BASH_SOURCE[0]}" >&2
}

# events turns the file into a JSON array of test events.
events() {
  jq -R 'fromjson? // empty' "$1" | jq -s '.'
}

cmd_summary() {
  [[ $# -eq 1 && -f $1 ]] || { usage; return 2; }
  events "$1" | jq -r --argjson max "${MAX_OUTPUT_LINES}" --argjson slowest "${SLOWEST}" --argjson threshold "${SLOW_THRESHOLD}" '
    def noise: test("^(=== (RUN|PAUSE|CONT|NAME)|\\s*$)");
    . as $all
    | [$all[] | select(.Test != null and (.Action | IN("pass", "fail", "skip")))] as $tests
    | [$all[] | select(.Test == null and (.Action | IN("pass", "fail", "skip")))] as $pkgs
    | ($tests | map(select(.Action == "pass")) | length) as $pass
    | ($tests | map(select(.Action == "fail")) | length) as $fail
    | ($tests | map(select(.Action == "skip")) | length) as $skip
    | ($pkgs | map(.Elapsed // 0) | add // 0) as $elapsed
    | ([$all[] | select(.Action == "output" and .Test == null and (.Output // "" | test("coverage: [0-9.]+% of statements")))]
       | map({key: .Package, value: (.Output | capture("coverage: (?<c>[0-9.]+)% of statements").c)}) | from_entries) as $cover
    | ([$tests[] | select(.Action == "fail") | {pkg: .Package, test: .Test}]) as $failed_all
    | ($failed_all | map(select(. as $f | ($failed_all | map(select(.pkg == $f.pkg and (.test | startswith($f.test + "/")))) | length) == 0))) as $failed
    | ($pkgs | map(select(.Action == "fail" and (. as $p | ($tests | map(select(.Package == $p.Package)) | length) == 0)))) as $broken
    | "## Go tests: \(if $fail > 0 or ($broken | length) > 0 then "❌ failed" else "✅ passed" end)\n\n"
      + "**\($pass)** passed · **\($fail)** failed · **\($skip)** skipped · \($elapsed * 100 | round / 100)s\n\n"
      + "| Package | Result | Time | Coverage |\n|---|---|---|---|\n"
      + ($pkgs | sort_by(.Package) | map("| `\(.Package)` | \(if .Action == "pass" then "✅ pass" elif .Action == "fail" then "❌ fail" else "⏭ skip" end) | \((.Elapsed // 0))s | \(if $cover[.Package] then $cover[.Package] + "%" else "–" end) |") | join("\n"))
      + "\n"
      + (if ($broken | length) > 0 then
          "\n### Packages that failed to build or run\n\n"
          + ($broken | map(. as $b | "<details open><summary><code>\($b.Package)</code></summary>\n\n```\n"
              + ([$all[] | select(.Package == $b.Package and .Test == null and .Action == "output") | .Output] | join("") | split("\n") | map(select(length > 0)) | .[0:$max] | join("\n"))
              + "\n```\n</details>") | join("\n\n")) + "\n"
        else "" end)
      + (if ($failed | length) > 0 then
          "\n### Failed tests\n\n"
          + ($failed | map(. as $f
              | ([$tests[] | select(.Package == $f.pkg and .Test == $f.test)][0].Elapsed // 0) as $t
              | "<details open><summary><code>\($f.test)</code> in <code>\($f.pkg)</code> (\($t)s)</summary>\n\n```\n"
              + ([$all[] | select(.Package == $f.pkg and .Test == $f.test and .Action == "output") | .Output] | join("") | split("\n") | map(select(noise | not)) | .[0:$max] | join("\n"))
              + "\n```\n</details>") | join("\n\n")) + "\n"
        else "" end)
      + (([$tests[] | select(.Action != "skip" and (.Elapsed // 0) >= $threshold)] | sort_by(-.Elapsed) | .[0:$slowest]) as $slow
         | if ($slow | length) > 0 then
             "\n### Slowest tests\n\n| Test | Package | Time |\n|---|---|---|\n"
             + ($slow | map("| `\(.Test)` | `\(.Package)` | \(.Elapsed)s |") | join("\n")) + "\n"
           else "" end)'
}

cmd_annotations() {
  [[ $# -ge 2 && $# -le 3 && -f $1 && -d $2 ]] || { usage; return 2; }
  local json=$1 dir=$2 module='' prefix=${3-$2}
  [[ -f ${dir}/go.mod ]] || { echo "error: ${dir}/go.mod not found" >&2; return 1; }
  module=$(awk '$1 == "module" { print $2; exit }' "${dir}/go.mod")
  prefix=${prefix#./}
  [[ ${prefix} != . ]] || prefix=''
  events "${json}" | jq -r --arg module "${module}" --arg prefix "${prefix}" '
    def enc: gsub("%"; "%25") | gsub("\r"; "%0D") | gsub("\n"; "%0A");
    def prop: enc | gsub(":"; "%3A") | gsub(","; "%2C");
    . as $all
    | [.[] | select(.Test != null and .Action == "fail")] as $failed
    | $failed[]
    | . as $f
    | ($f.Package | ltrimstr($module) | ltrimstr("/")) as $sub
    | ([$prefix, $sub] | map(select(length > 0)) | join("/")) as $base
    | [$all[] | select(.Package == $f.Package and .Test == $f.Test and .Action == "output") | .Output]
    | join("") | split("\n")[]
    | capture("^\\s+(?<file>[^\\s:]+\\.go):(?<line>[0-9]+):\\s?(?<msg>.*)$")?
    | "::error file=\(([$base, .file] | map(select(length > 0)) | join("/")) | prop),line=\(.line),title=\("Test failure: " + $f.Test | prop)::\(.msg | enc)"'
}

main() {
  local sub=${1:-}
  shift || true
  case ${sub} in
    summary) cmd_summary "$@" ;;
    annotations) cmd_annotations "$@" ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

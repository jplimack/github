#!/usr/bin/env bash
# Helpers shared by the <lang>-ci-stage.sh scripts. Source it; it defines functions only.

# die <message> prints an error to stderr and fails.
die() {
  echo "error: $1" >&2
  return 1
}

# split <string> prints each whitespace-separated word on its own line.
split() {
  local -a words
  read -ra words <<<"$1"
  [[ ${#words[@]} -eq 0 ]] || printf '%s\n' "${words[@]}"
}

# export_env <lines> exports one KEY=VALUE per line.
export_env() {
  local line
  while IFS= read -r line; do
    [[ -z ${line} ]] && continue
    [[ ${line} == *=* ]] || die "env line '${line}' is not KEY=VALUE"
    export "${line?}"
  done <<<"$1"
}

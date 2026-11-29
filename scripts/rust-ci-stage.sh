#!/usr/bin/env bash
# One stage of rust-ci, run from the Cargo workspace directory.
#   rust-ci-stage.sh <fmt|lint|test|doc|msrv|fuzz|integration|e2e|audit|deny|build>
# Settings come from RUST_CI_* environment variables; extra argument strings are whitespace-separated.
#   RUST_CI_CLIPPY_ARGS RUST_CI_DENY_WARNINGS(true) RUST_CI_NEXTEST(false) RUST_CI_TEST_ARGS RUST_CI_MSRV
#   RUST_CI_FUZZ_TIME(30s) RUST_CI_FUZZ_TOOLCHAIN(nightly) RUST_CI_INTEGRATION RUST_CI_E2E RUST_CI_E2E_SETUP
#   RUST_CI_STAGE_ENV (KEY=VALUE per line) RUST_CI_BUILD_ARGS
set -euo pipefail

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" >&2
}

die() {
  echo "error: $1" >&2
  exit 1
}

# split <string> prints each whitespace-separated word on its own line.
split() {
  local word
  for word in $1; do
    printf '%s\n' "${word}"
  done
}

# to_seconds turns 30, 30s, 2m or 1h into seconds.
to_seconds() {
  local value=$1
  case ${value} in
    *s) echo "${value%s}" ;;
    *m) echo $((${value%m} * 60)) ;;
    *h) echo $((${value%h} * 3600)) ;;
    *[!0-9]*) die "cannot read the fuzz time '${value}'" ;;
    *) echo "${value}" ;;
  esac
}

# export_stage_env exports the KEY=VALUE lines of RUST_CI_STAGE_ENV.
export_stage_env() {
  local line
  while IFS= read -r line; do
    [[ -z ${line} ]] && continue
    [[ ${line} == *=* ]] || die "stage env line '${line}' is not KEY=VALUE"
    # shellcheck disable=SC2163 # the line is a KEY=VALUE assignment, exported by its content
    export "${line}"
  done <<<"${RUST_CI_STAGE_ENV:-}"
}

stage_fuzz() {
  local seconds toolchain=${RUST_CI_FUZZ_TOOLCHAIN:-nightly} target found=false
  seconds=$(to_seconds "${RUST_CI_FUZZ_TIME:-30s}")
  while IFS= read -r target; do
    [[ -z ${target} ]] && continue
    found=true
    echo "== fuzzing ${target} for ${seconds}s" >&2
    cargo "+${toolchain}" fuzz run "${target}" -- "-max_total_time=${seconds}"
  done < <(cargo "+${toolchain}" fuzz list)
  ${found} || die "no fuzz targets found; add one with cargo fuzz add"
}

stage_command() { # <label> <command>
  [[ -n $2 ]] || die "$1 needs a command"
  export_stage_env
  bash -euo pipefail -c "$2"
}

main() {
  [[ $# -eq 1 ]] || { usage; return 2; }
  local -a extra=()
  local word
  case $1 in
    fmt) cargo fmt --all --check ;;
    lint)
      while IFS= read -r word; do [[ -z ${word} ]] || extra+=("${word}"); done < <(split "${RUST_CI_CLIPPY_ARGS:-}")
      if [[ ${RUST_CI_DENY_WARNINGS:-true} == true ]]; then
        cargo clippy --all-targets --all-features "${extra[@]+"${extra[@]}"}" -- -D warnings
      else
        cargo clippy --all-targets --all-features "${extra[@]+"${extra[@]}"}"
      fi
      ;;
    test)
      while IFS= read -r word; do [[ -z ${word} ]] || extra+=("${word}"); done < <(split "${RUST_CI_TEST_ARGS:-}")
      if [[ ${RUST_CI_NEXTEST:-false} == true ]]; then
        cargo nextest run --all-features "${extra[@]+"${extra[@]}"}"
      else
        cargo test --all-features "${extra[@]+"${extra[@]}"}"
      fi
      ;;
    doc) RUSTDOCFLAGS='-D warnings' cargo doc --no-deps --all-features ;;
    msrv)
      [[ -n ${RUST_CI_MSRV:-} ]] || die "msrv needs RUST_CI_MSRV"
      cargo "+${RUST_CI_MSRV}" check --all-targets --all-features
      ;;
    fuzz) stage_fuzz ;;
    integration)
      stage_command integration "${RUST_CI_INTEGRATION:-}"
      ;;
    e2e)
      if [[ -n ${RUST_CI_E2E_SETUP:-} ]]; then
        bash -euo pipefail -c "${RUST_CI_E2E_SETUP}"
      fi
      stage_command e2e "${RUST_CI_E2E:-}"
      ;;
    audit) cargo audit ;;
    deny) cargo deny check ;;
    build)
      while IFS= read -r word; do [[ -z ${word} ]] || extra+=("${word}"); done < <(split "${RUST_CI_BUILD_ARGS:-}")
      cargo build --release --all-features "${extra[@]+"${extra[@]}"}"
      ;;
    *) usage; return 2 ;;
  esac
}

main "$@"

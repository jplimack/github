# rust-ci

Reusable workflow: format, lint, test, document, fuzz and audit a Rust workspace. It follows the [toolchain contract](toolchain-contract.md); each stage is a parallel job enabled by an input.

File: [`.github/workflows/rust-ci.yaml`](../.github/workflows/rust-ci.yaml)

## Usage

```yaml
permissions:
  contents: read
jobs:
  rust:
    uses: jplimack/github/.github/workflows/rust-ci.yaml@v1
    with:
      runs-on: ubicloud-standard-2
      toolchains: '["stable","beta"]'
      msrv: 1.80.0
      fuzz-time: 30s
```

## Inputs

| Input | Default | Stage |
|---|---|---|
| `runs-on` | `ubuntu-latest` | all. See [runners](runners.md). |
| `working-directory` | `.` | all |
| `toolchain` | `stable` | every stage but the test matrix, fuzz and msrv |
| `toolchains` | empty | test matrix, a JSON array; empty uses `toolchain` |
| `fmt` | `true` | `cargo fmt --all --check` |
| `lint`, `clippy-args`, `deny-warnings` | `true`, empty, `true` | `cargo clippy --all-targets --all-features -- -D warnings` |
| `test`, `nextest`, `test-args` | `true`, `false`, empty | `cargo test` or `cargo nextest run` |
| `doc` | `true` | `cargo doc --no-deps` with rustdoc warnings denied |
| `msrv` | empty | `cargo +<msrv> check`; empty skips |
| `fuzz-time`, `fuzz-toolchain` | empty, `nightly` | `cargo fuzz run` for every target, for the time per target (`30s`, `2m`); empty skips |
| `integration`, `integration-env` | empty | shell command; `KEY=VALUE` per line |
| `e2e`, `e2e-env`, `e2e-setup` | empty | shell command, with an optional setup command |
| `vuln`, `deny` | `true`, `false` | `cargo audit`; also `cargo deny check` (needs `deny.toml`) |
| `build`, `build-args` | `false`, empty | `cargo build --release --all-features` |

Outputs: `<stage>-result` for `fmt`, `lint`, `test`, `doc`, `msrv`, `fuzz`, `integration`, `e2e`, `vuln` and `build` (`success`, `failure`, `cancelled`, `skipped`).

## Caching

CI stages restore the cargo registry and target directory with Swatinem/rust-cache, keyed on `Cargo.lock`, through [rust-setup](rust-setup.md). The release workflows build without caches.

## How it is tested

`tests/rust-ci/test.sh` checks the command each stage builds, with a fake `cargo` (34 assertions). [`test-rust-ci.yaml`](../.github/workflows/test-rust-ci.yaml) runs every stage on a good crate with a fuzz target, and runs `fmt`, `lint` and `test` on a crate that fails all three, asserting each fails.

# rust-setup

Composite action: install a Rust toolchain with `rustup`, cache the cargo registry and target directory, and optionally install cargo tools. Every stage of [rust-ci](rust-ci.md) uses it.

File: [`.github/actions/rust-setup`](../.github/actions/rust-setup/action.yml)

## Usage

```yaml
steps:
  - uses: actions/checkout@<sha> # vX.Y.Z
  - uses: jplimack/github/.github/actions/rust-setup@v1
    with:
      toolchain: stable
      components: clippy rustfmt
      tools: cargo-nextest
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `working-directory` | input | `.` | Cargo workspace; the cache is keyed on its `Cargo.lock`. |
| `toolchain` | input | `stable` | Installed and made the default. |
| `components` | input | empty | Space-separated rustup components. |
| `cache` | input | `true` | Turn off for release builds, where a restored cache would weaken the build's integrity. |
| `tools` | input | empty | Comma list of cargo tools installed as prebuilt binaries. |
| `version` | output | | `rustc --version`. |

If `rustup` is missing from the runner image it is installed first.

## How it is tested

[`test-rust-setup.yaml`](../.github/workflows/test-rust-setup.yaml) runs the action and asserts the version output and that clippy and rustfmt are present.

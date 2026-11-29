# resolve-go-version

Composite action: read the Go version a `go.mod` asks for.

File: [`.github/actions/resolve-go-version`](../.github/actions/resolve-go-version/action.yml)

## Usage

```yaml
steps:
  - uses: actions/checkout@<sha> # vX.Y.Z
  - id: go
    uses: jplimack/github/.github/actions/resolve-go-version@v1
    with:
      go-mod-path: services/api/go.mod
  - run: echo "Go is ${{ steps.go.outputs.go-version }}"
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `go-mod-path` | input | `go.mod` | Path to the `go.mod` file. |
| `go-version` | output | | The resolved version, for example `1.27.4`. |

The `toolchain` line wins; `toolchain default` is ignored and the `go` line is used. The step fails if the file is missing or has neither line.

## How it is tested

`tests/resolve-go-version/test.sh` runs the underlying script against fixture `go.mod` files, including the failure cases. [`ci.yaml`](../.github/workflows/ci.yaml) also runs the real action against `tests/go-ci/fixture/go.mod` and asserts the output.

## Why `go-ci` does not use it

A reusable workflow cannot safely call a sibling action in this repository: `uses: ./...` resolves against the caller's repository, and a pinned `@v1` reference would mix versions. `go-ci` therefore relies on `actions/setup-go` directly. This action is for callers.

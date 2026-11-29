# homebrew-release

Reusable workflow: turn the archives of a GitHub release into a Homebrew **formula** or **cask** and publish it to a tap, for public or private source repositories and taps. It refuses to publish any archive whose SLSA provenance it cannot verify.

File: [`.github/workflows/homebrew-release.yaml`](../.github/workflows/homebrew-release.yaml)

## Usage

```yaml
jobs:
  brew:
    uses: jplimack/github/.github/workflows/homebrew-release.yaml@v1
    with:
      tag: v1.2.3
      name: myapp
      desc: Does the thing
      homepage: https://example.com/myapp
      license: MIT
      assets: |
        macos-arm64=myapp_{version}_darwin_arm64.tar.gz
        macos-amd64=myapp_{version}_darwin_amd64.tar.gz
        linux-amd64=myapp_{version}_linux_amd64.tar.gz
      tap: owner/homebrew-tap
      signer-workflow: jplimack/github/.github/workflows/go-release.yaml
    secrets:
      tap-token: ${{ secrets.TAP_TOKEN }}
```

For a cask set `kind: cask`, the macOS assets, and `app: "My App.app"` (or a `binary`).

## What it does

1. Downloads each archive from the release with `gh release download` (works for private repositories).
2. **Verifies every archive's provenance** pinned to `signer-workflow` (and `signer-digest`); one that does not verify stops the workflow before anything is generated. Set `require-attestation: false` only for archives built elsewhere.
3. Computes SHA-256 digests and generates the file with [`scripts/homebrew-generate.sh`](../scripts/homebrew-generate.sh), checked with `ruby -c` and `brew style` when Homebrew is on the runner.
4. Publishes with [`scripts/homebrew-publish.sh`](../scripts/homebrew-publish.sh): `mode: pr` (default) pushes a branch `name-version` to the tap and opens a pull request; `direct` pushes to the tap's default branch. An unchanged file is not an error.

`dry-run: true` stops after step 3 and touches nothing. The generated file is the `rendered` output.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `tag`, `name`, `desc`, `homepage`, `license` | required | What is published. The version is the tag without a leading `v`. |
| `kind` | `formula` | `formula` or `cask`; a cask is macOS only. |
| `assets` | required | `platform=archive` lines: `macos-arm64`, `macos-amd64`, `linux-arm64`, `linux-amd64`. `{version}` is replaced. |
| `binary`, `app`, `test-command` | name, empty, name | Executable in the archive, a cask's `.app`, the formula's `--version` test. |
| `source-repository` | calling repo | Repository whose release holds the archives. |
| `tap` | empty | `owner/homebrew-name`. Not needed with `dry-run`. |
| `mode` | `pr` | `pr` or `direct`. |
| `private` | `false` | The source repository is private; see below. |
| `signer-workflow`, `signer-digest` | empty | What the archives are verified against. Required while `require-attestation` is true. |
| `require-attestation`, `dry-run` | `true`, `false` | |

Secrets: `tap-token` (a fine-grained token or app token that can push a branch and open pull requests in the tap) and `source-token` (reads a private source repository's releases; defaults to `GITHUB_TOKEN`, which only works for the calling repository).

## Private repositories and taps

- **Private tap**: nothing special in the file; users `brew tap owner/name` with their own credentials.
- **Private source repository**: set `private: true` and give `source-token`. A formula then `require_relative`s `lib/private_strategy.rb` (installed in the tap from [`templates/homebrew/private_strategy.rb`](../templates/homebrew/private_strategy.rb)) and uses `GitHubPrivateRepositoryReleaseDownloadStrategy`; a cask sends `Authorization: Bearer #{ENV["HOMEBREW_GITHUB_API_TOKEN"]}` as a header. **Whoever installs needs `HOMEBREW_GITHUB_API_TOKEN`** with read access to the source repository.

## How it is tested

`tests/homebrew-release/generate.test.sh` (32 assertions, every output checked with `ruby -c`) and `publish.test.sh` (21 assertions, against a real bare git repository) cover the scripts. [`test-homebrew-release.yaml`](../.github/workflows/test-homebrew-release.yaml) runs the workflow in dry-run mode on the attested GitHub CLI release (the formula must come out right) and a plain job proves the verification step refuses an archive that is not attested by the pinned signer (a reusable-workflow call cannot be an expected failure).

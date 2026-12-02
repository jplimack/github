# release-please and the release process

Reusable workflow: on pull requests it checks commits ([conventional-commits](conventional-commits.md)) and that the committed release-please config matches a preset; on a push to the default branch it runs [release-please](https://github.com/googleapis/release-please), then moves the floating tags and verifies them. This repository's own release is a thin caller of it.

File: [`.github/workflows/release-please.yaml`](../.github/workflows/release-please.yaml)

## Usage

```yaml
name: Release
on:
  pull_request:
  push:
    branches: [main]
permissions:
  contents: read
concurrency:
  group: release-${{ github.event_name }}-${{ github.ref }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
jobs:
  release:
    permissions:
      contents: write # release-please pushes the release branch and tag; a caller must grant what a called job asks for
      pull-requests: write # the release PR, and the commit check's comment on PRs
    uses: tx0tx/github/.github/workflows/release-please.yaml@v2
    with:
      preset: go
      app-client-id: ${{ vars.ORG_RELEASE_PLEASE_CLIENT_ID }}
    secrets:
      app-private-key: ${{ secrets.ORG_RELEASE_PLEASE_PRIVATE_KEY }}
```

The organization provides the App credentials to every repository as the variable `ORG_RELEASE_PLEASE_CLIENT_ID` and the secret `ORG_RELEASE_PLEASE_PRIVATE_KEY`, which is why the example reads those names. **Private repositories on GitHub Free cannot read organization secrets**, so they keep a repository-level secret (and variable) and pass those instead.

Commit the matching config once (`merge-release-config.sh build` prints it, see below) together with `.release-please-manifest.json`.

## Inputs, secrets, outputs

| Name | Default | Meaning |
|---|---|---|
| `runs-on` | `ubuntu-latest` | Runner label. See [runners](runners.md). |
| `preset` | `simple` | `simple`, `actions`, `go`, `node`, `rust` or `base`. `none` skips the preset check and uses `config-file` as is (bypass). |
| `config-overrides` | `{}` | JSON object deep-merged over the preset. |
| `config-file` | `release-please-config.json` | Committed config that release-please reads. |
| `manifest-file` | `.release-please-manifest.json` | Committed manifest. |
| `check-commits` | `true` | Run the conventional-commits check on pull requests. |
| `merge-method` | `both` | `rebase`, `squash` or `both`; passed to that check. |
| `floating-tags` | `auto` | `auto` (on for `actions`, off otherwise), `true` or `false`. |
| `app-client-id` | empty | Client id of a GitHub App (pass your repository variable; a reusable workflow cannot read the caller's variables). |
| secret `app-private-key` | | Private key of that App. |
| secret `github-token` | | Token used when no App is set. Empty falls back to this workflow's own `GITHUB_TOKEN`, which can open the release PR but whose events start no CI. |
| output `release-created`, `tag-name` | | Whether this run published a release of the root package, and its tag. In a monorepo with no root package (`".": null`) `release-created` is always false. |
| output `releases-created`, `paths-released` | | Whether this run published a release of any package, and the JSON list of released package paths (`[]` when none). Gate a monorepo's publish job on `releases-created`. |

## Presets

Layers, later wins: [`base.json`](../release-please/presets/base.json) (changelog sections, `chore: release ${version}` title, `v` prefix, pre-major flags, root package `.`), then the preset, then `config-overrides`.

| Preset | Adds |
|---|---|
| `simple` | `release-type: simple` |
| `actions` | `simple` plus `extra-files` `README.md` and `action.yml`, so `# x-release-please-version` markers in them are kept current (missing files are ignored); floating tags on |
| `go` | `release-type: go` |
| `node` | `release-type: node` (`package.json` and lock file) |
| `rust` | `release-type: rust` (`Cargo.toml` and `Cargo.lock`) |

Merge rules: objects merge key by key, arrays and scalars replace, and a `null` deletes a key. A monorepo drops the root package and lists its own:

```json
{"include-component-in-tag": true,
 "packages": {".": null, "services/api": {"release-type": "go", "component": "api"}, "web": {"release-type": "node"}}}
```

### Why the config is committed and checked, not injected

release-please reads its config from the repository through the GitHub API, never from the runner's disk, so a workflow cannot hand it a generated file. The preset is therefore the source of truth and the committed file must equal it: on every pull request the `Config matches preset` job runs `scripts/merge-release-config.sh check` and fails with a diff (and the expected file in the job summary) when it drifts. To create or refresh the file:

```bash
git clone --depth 1 --branch v1 https://github.com/tx0tx/github /tmp/jp
/tmp/jp/scripts/merge-release-config.sh build --preset go --overrides '{}' > release-please-config.json
```

## Tokens

Events created by the default `GITHUB_TOKEN` do not start other workflow runs, so a release PR opened with it would never get its required checks and could not be merged. Use a GitHub App: install it with `Contents` and `Pull requests` write access, store its client id as a variable and its key as a secret, and pass both. Without an App, pass a personal access token as the `github-token` secret. If `app-client-id` is set but the private key secret is empty, the run warns and falls back too. With neither, the workflow uses its own `GITHUB_TOKEN`: releases and release PRs work, but the release PR gets no CI. Let the App (or token owner) bypass tag protection so it can move `vX` and `vX.Y`.

## How a release happens

1. Merge PRs whose commits are conventional commits (`feat:`, `fix:`, `feat!:` ...). This repository allows rebase merges, so release-please reads every commit, not the PR title; [conventional-commits](conventional-commits.md) fails a PR whose commits or title are invalid.
2. release-please opens or updates a release PR with the changelog and next version.
3. Merging the release PR creates `vX.Y.Z` and a GitHub release.
4. In the same run (floating tags on), [`scripts/floating-tags.sh`](../scripts/floating-tags.sh) force-moves `vX` and `vX.Y`, refusing to move either backwards, and [`scripts/verify-tags.sh`](../scripts/verify-tags.sh) fails the run unless all three tags point at one commit.

| Reference | Moves with |
|---|---|
| `@v1` | every `1.x.y` release |
| `@v1.2` | every `1.2.y` release |
| `@v1.2.3` | never |

| Change | Version bump |
|---|---|
| `fix:` | patch |
| `feat:` | minor |
| `feat!:` or a `BREAKING CHANGE:` footer | major |

Removing or renaming a workflow, action, input, output or secret, or changing a default, is breaking. The first release of a repository can start at `1.0.0` with a `Release-As: 1.0.0` commit footer.

## This repository

[`release.yaml`](../.github/workflows/release.yaml) calls this workflow with `preset: simple`, `floating-tags: true`, the organization's App variable and secret (`ORG_RELEASE_PLEASE_*`), and `ubicloud-standard-2`; a test proves `simple` reproduces `release-please-config.json` exactly, so behavior is unchanged. In the `main` ruleset require only the `ci-gate` check (see [repo CI](repo-ci.md)). See [ADR-0001](adr/ADR-0001-release-train-release-please-three-tags.md).

## How it is tested

`tests/release-please/merge.test.sh` covers the merge script: every preset, base-layer sharing, equality of `simple` with this repository's live config, overrides (scalar, array, nested, null delete, monorepo), rejected input, extends cycles, drift detection and the floating default. Every preset's output, and a monorepo override, was also validated once against release-please 17.11.2's own config schema and release-type list. [`test-release-please.yaml`](../.github/workflows/test-release-please.yaml) runs the pull-request jobs for real on two runners and the nested commit check. The release job (token, release-please, floating tags) only runs on a push to the default branch and is not exercised before merge.

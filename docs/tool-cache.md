# tool-cache

Composite action: restore or save a cache for tool downloads and databases under one key scheme.

File: [`.github/actions/tool-cache`](../.github/actions/tool-cache/action.yml)

## Key scheme

`jp-<tool>-<os>-<arch>-<version>-<hash>`, all lowercase. `hash` is the hash of the files in `hash-files` (for example a config file), or `nohash`. `scripts/tool-cache.sh key` builds it and rejects anything outside letters, digits, `.`, `-` and `_`.

## Usage

```yaml
steps:
  - id: cache
    uses: jplimack/github/.github/actions/tool-cache@v1
    with:
      tool: typos
      version: v1.52.2
      path: ~/.cache/jp-typos
  - run: ./fetch-and-run   # fills the path on a miss
  - uses: jplimack/github/.github/actions/tool-cache@v1
    with:
      mode: save
      tool: typos
      version: v1.52.2
      path: ~/.cache/jp-typos
      cache-hit: ${{ steps.cache.outputs.cache-hit }}
```

## Rules

- **Restore everywhere**, pull requests included.
- **Save only on the default branch**, from a push or schedule. Pull requests and forks cannot write entries other branches would read, so they cannot poison the cache.
- **Never in release, tag or attested jobs.** The action fails when the event is `release` or the ref is a tag. Callers must also not use it in any job that builds an attested artifact: a restored cache is an unsigned input (see [SLSA rules](../.claude/rules/slsa.md)).
- Version the key with the tool or database date, so an upgrade never reads old data.

Inputs: `mode` (`restore` default, or `save`), `tool`, `version`, `path`, `hash-files`, `cache-hit`. Outputs: `key`, `cache-hit`, `should-save`.

Container images are not cached here; see [run-tool](run-tool.md).

## How it is tested

`tests/tool-cache/test.sh` covers the key scheme, the save policy per event and ref, and the release refusal. [`test-tool-cache.yaml`](../.github/workflows/test-tool-cache.yaml) runs the real action and checks the key format and that a pull request does not save.

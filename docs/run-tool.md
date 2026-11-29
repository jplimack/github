# run-tool

Composite action: run a tool from a container image that is listed by name in [`tools/images.lock`](../tools/images.lock) and pinned by digest. Every lint and check workflow here runs its tools through it, so the hardening and the pins exist once (see [DRY](../.claude/rules/dry.md)).

File: [`.github/actions/run-tool`](../.github/actions/run-tool/action.yml)

## Usage

```yaml
steps:
  - uses: actions/checkout@v7
  - id: lint
    uses: jplimack/github/.github/actions/run-tool@v1
    with:
      tool: actionlint
      args: |
        -color
        .github/workflows/ci.yaml
      summary: 'true'
  - run: echo "ran ${{ steps.lint.outputs.digest }}"
```

## Inputs and outputs

| Name | Kind | Default | Meaning |
|---|---|---|---|
| `tool` | input | required | Name in the lock file. An unlisted name fails the step. |
| `args` | input | empty | Tool arguments, one per line (no shell splitting). |
| `workspace` | input | `.` | Directory mounted at `/work`, also the working directory. |
| `write` | input | `false` | Mount the workspace read-write. |
| `network` | input | `false` | Allow network. Default is `--network none`. |
| `entrypoint` | input | image default | Override the entrypoint, for images that bundle several tools. |
| `summary` | input | `false` | Append the tool output to the job summary (first 200 lines). |
| `annotate` | input | `false` | Turn `file:line:col: message` lines in the output into error annotations. |
| `log-file` | input | empty | Also write the output to this file. |
| `lock-file` | input | this repo's lock | Use your own lock file with the same format. |
| `exit-code` | output | | The tool's exit code; with `continue-on-error` it tells findings from infrastructure failures. |
| `image`, `digest` | output | | What ran. Set before the tool starts, so they exist after a failure. |

The step's exit code is the tool's exit code.

## What the container gets

`docker run --rm --cap-drop ALL --security-opt no-new-privileges --read-only --pids-limit 512 --network none --user <runner uid:gid> --tmpfs /tmp --env HOME=/tmp --volume <workspace>:/work:ro`. Write access and network are opt-in per call. `scripts/run-tool.sh` (not the composite action) also takes repeatable `--mount host:container[:ro]` and `--env NAME`, used by `vuln-scan` for its output directory, database cache and registry credentials.

Each call appends a line to the job summary and a `tool<TAB>image<TAB>digest` row to `$RUNNER_TEMP/jp-tools-used.tsv`, which `build-inputs` reads to record tool digests.

## The lock file

One line per tool: `<name> <image> <sha256:digest> <verify> # renovate: datasource=docker depName=<image> tag=<tag>`. The digest is the multi-arch index digest. Renovate (a regex manager in [`renovate.json`](../renovate.json)) rewrites the digest and tag together. `scripts/lock-lookup.sh` parses and validates it: an image with a tag, a short digest, a missing `verify` column or a duplicate name is an error.

`verify` is `none`, `gh-attestation:<owner>` (runs `gh attestation verify oci://<ref> --owner <owner>`) or `cosign:<issuer>=<identity-regexp>` (runs `cosign verify`). The step fails before the container starts if verification fails. Use a verifying value whenever the publisher offers one.

## Image vetting

Rule: official upstream images only, pinned by digest. Each image is checked for publisher, signatures or attestations, last update and size, and the result is recorded in the PR that adds it and here.

| Tool | Image | Publisher | Signed or attested | Updated | Verdict |
|---|---|---|---|---|---|
| actionlint 1.7.12 | `rhysd/actionlint` | the tool's author (linked from the upstream README) | BuildKit provenance and SBOM in the index; no cosign signature, no GitHub attestation | 2026-03-30 | accepted, pinned by digest, `verify: none` |
| syft v1.57.2 | `ghcr.io/anchore/syft` | Anchore, the tool's author | none: no cosign signature on the index or tag, no GitHub attestation (checked 2026-11-29) | current release | accepted, pinned by digest, `verify: none` |
| trivy 0.76.2 | `ghcr.io/aquasecurity/trivy` | Aqua Security, the tool's author | cosign keyless signature from `github.com/aquasecurity/trivy` workflows, verified 2026-11-29 | current release | accepted, `verify: cosign:` |

## Caching

Image layers are not cached; use [`tool-cache`](tool-cache.md) for downloads and databases.

## How it is tested

`tests/run-tool/test.sh` fakes `docker`, `gh` and `cosign` and asserts the exact flags, the read-only mount, the digest output and summary, exit-code passthrough and both verification paths, including a failed verification that stops the run. [`test-run-tool.yaml`](../.github/workflows/test-run-tool.yaml) runs the real action on two runners against the real image: a version call, a deliberately broken workflow that must fail, and an unlisted tool that must be refused.

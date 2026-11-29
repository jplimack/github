# Attestation predicates

The signed statements this repo defines. Predicate type URIs live under `https://jplimack.github.io/github/predicates/`.

## build-inputs v1

Type: `https://jplimack.github.io/github/predicates/build-inputs/v1`, produced by [`build-inputs`](build-inputs.md).

| Field | Meaning |
|---|---|
| `schemaVersion` | `1` |
| `source` | Repository, commit and ref the workflows were loaded from. |
| `entrypoints` | The entry workflows. |
| `uses` | Every workflow, composite action and docker image reachable through `uses:`, transitively, each with its resolved commit SHA or digest and whether it is third-party. |
| `tools` | Tool name to version. |
| `baseImages` | Base images by digest. |
| `unpinned` | References that were not a full SHA or digest. |
| `counts` | Totals of workflows, actions, docker images, third-party references and unpinned references. |

Other predicates (SLSA provenance, SBOM, vulnerability scan, review evidence) are added with the attestation actions; see [ADR-0004](adr/ADR-0004-attestation-model.md).

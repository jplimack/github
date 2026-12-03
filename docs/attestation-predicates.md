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

## review-evidence v1

Type: `https://jplimack.github.io/github/predicates/review-evidence/v1`, produced by [`evidence`](evidence.md).

| Field | Meaning |
|---|---|
| `repository`, `commit` | What the evidence is for. |
| `pullRequest` | `number`, `url`, `baseRef`, `mergedAt`, `mergedBy`; `null` when no pull request is associated with the commit. |
| `approvals` | People whose latest review is an approval: `login`, `submittedAt`. |
| `requiredApprovals` | Approvals the branch rules require; `null` when the rules could not be read. |
| `approvalsMet` | Whether `approvals` reaches `requiredApprovals`; `null` when unknown. |
| `checks` | Each check and its result (`success`, `failure`, `pending`). |
| `note` | States gaps honestly: no pull request, a branch that requires no approvals, or branch rules that could not be read (then `requiredApprovals` and `approvalsMet` are null). |

## test-evidence v1

Type: `https://jplimack.github.io/github/predicates/test-evidence/v1`.

| Field | Meaning |
|---|---|
| `repository`, `commit`, `runUrl` | What and where. |
| `stages` | Stage name to result. |
| `allPassed` | True when every stage is `success` or `skipped`. |
| `coverage`, `fuzzTime` | Coverage percentage and fuzz time per target; `null` when not measured. |
| `tools` | Tool name to version. |

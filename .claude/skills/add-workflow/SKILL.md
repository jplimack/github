---
name: add-workflow
description: Adds a reusable workflow or composite action to tx0tx/github with its tests, docs, README entry and CI wiring. Use when asked to add, extend or port a workflow, action or language toolchain (go, node, rust) here. Does not trigger for editing one existing workflow's logic, for caller repositories, or for release-please configuration.
---

# Add a workflow or action

Read `.claude/rules/dry.md`, `slsa.md` and `small-prs.md` first. Search before writing: the step may already exist.

1. **Pick the kind.** Pipeline or anything that builds, signs or publishes → reusable workflow. A step two or more workflows share → composite action. Logic with branches → a script in `scripts/` (or beside the action).
2. **Write the smallest PR** (about 500 lines). Plan the PR sequence first if it will not fit.
3. **Workflow**: `workflow_call` with a `runs-on` input defaulting to `ubuntu-latest`, described inputs, top-level `permissions: contents: read`, job-level elevation only, `timeout-minutes`, SHA-pinned third-party `uses:` with a `# vX.Y.Z` comment. Reach shared actions through the self-checkout step (ADR-0005).
4. **Artifacts**: attest by digest with the full set in `slsa.md`, and include `build-inputs`. Never sign from a composite action or a PR.
5. **Tests**: `tests/<name>/` with fixtures; a `test-<name>.yaml` called from `ci.yaml` or the `ci-*.yaml` shard of its area (`make check-workflow-budget` keeps each under the 50-reusable-workflow limit); shell tests for scripts. `make check-tests` must pass.
6. **Docs**: `docs/<name>.md` (usage, inputs, outputs, permissions, how it is tested) and an entry in the README index. `make check-docs` must pass.
7. **Verify**: `make lint test check`, then CI green on the PR. Use conventional commit titles; additive inputs are `feat:`, removals are `feat!:`.
8. **New language**: follow ADR-0006 (same stage and input names as `go-ci`).

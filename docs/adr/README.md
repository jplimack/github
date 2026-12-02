# Architecture decisions

| ID | Decision | Status |
|---|---|---|
| [ADR-0001](ADR-0001-release-train-release-please-three-tags.md) | Release with release-please and push vX, vX.Y and vX.Y.Z tags using a GitHub App token | accepted |
| [ADR-0002](ADR-0002-runs-on-input-defaults-to-ubuntu-latest.md) | Reusable workflows take a runs-on input defaulting to ubuntu-latest | accepted |
| [ADR-0003](ADR-0003-convention-test-gate-and-ci-gate-check.md) | Enforce tests with a tests/<name>/ convention check and one required ci-gate job | accepted |
| [ADR-0004](ADR-0004-attestation-model.md) | Attest every artifact publicly from a reusable workflow, with build inputs in the signature | accepted |
| [ADR-0005](ADR-0005-actions-vs-workflows-and-self-checkout.md) | Pipelines are reusable workflows; shared steps are composite actions reached by checking out this repo at job.workflow_sha | accepted |
| [ADR-0006](ADR-0006-toolchain-contract.md) | Go, Node and Rust pipelines share one contract of stage names and input names | accepted |
| [ADR-0007](ADR-0007-immutable-releases.md) | Enable GitHub immutable releases so vX.Y.Z tags cannot move | accepted |
| [ADR-0008](ADR-0008-shard-ci-workflows-and-gate-on-runs.md) | Shard CI into several workflows and gate on their runs | accepted |

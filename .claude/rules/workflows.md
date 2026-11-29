---
paths:
  - ".github/workflows/**"
  - ".github/actions/**"
---

# Workflow and action conventions

- Every input, output and secret has a `description`.
- Every job sets `timeout-minutes`; PR-triggered workflows set `concurrency` with `cancel-in-progress`.
- Shell steps read values through `env:`, never `${{ }}` interpolation inside `run:` (script injection).
- Update `docs/<name>.md` and the README index in the same PR as the workflow or action.

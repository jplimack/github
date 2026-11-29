# DRY

Everything in this repo is written once. Search for existing code before adding any (codemogger, then grep), reuse it, and extract on the second use, not the third.

| What | Lives in |
|---|---|
| A pipeline, or anything that builds, signs or publishes | reusable workflow `.github/workflows/<name>.yaml` |
| A step used by two or more workflows | composite action `.github/actions/<name>/` |
| Logic with branches or parsing | a script in `scripts/` (or beside its action), tested in `tests/` |
| A version, tool pin or default | one place: a Makefile variable, an input default with a `# renovate:` comment, or a preset |
| The same inputs across languages | the toolchain contract (ADR-0006): identical input names, documented once |
| Comments on pull requests | the `pr-comment` action only; nothing else calls `create-or-update-comment` |

- A reusable workflow reaches shared actions and scripts by checking out this repo at `job.workflow_sha` (ADR-0005), never by copying them.
- A fact is documented on one page and linked from the others.
- `make check-dry` (not built yet; reviewers enforce until it lands) fails on identical multi-line `run:` blocks and duplicated version pins.

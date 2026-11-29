@AGENTS.md

## Rules and skills
| Loads | Rules |
|---|---|
| Always | `charlotte.md` · `invariants.md` · `dry.md` · `small-prs.md` · `efficiency.md` |
| `.github/workflows/**`, `.github/actions/**` | `workflows.md` |
| `.github/**`, `scripts/**`, `docs/**` | `slsa.md` |

Project skill: `add-workflow` (every new workflow or action). Skills: `charlotte-groom` (make the backlog ready), `charlotte-feature` (build a ready task or a feature),
`charlotte-improve` (fix the rules and skills that misled), plus user-scope `github-actions`, `ci-drift`.

## Gotchas
- PRs/tags created with `GITHUB_TOKEN` trigger no workflows; release-please and the floating-tag job use the GitHub App token.
- `uses: ./...` inside a reusable workflow resolves against the *caller's* repo; call siblings by `jplimack/github/...@ref`.

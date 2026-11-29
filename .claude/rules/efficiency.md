# API efficiency

The GitHub API token budget is shared by every job in the repo. Spend it last.

- **Events over polling.** React to `workflow_run`, `check_suite`, `pull_request` instead of looping. Poll only when no event exists, and say why.
- **Git over REST.** Changed files, line counts and commit messages come from `git fetch` + `git diff`/`git log`, not file-listing endpoints.
- **Event payload before the API.** `github.event.*` already holds the PR number, SHAs, labels, title and author. Read it first.
- **GraphQL batching.** One query for many objects; paginate only when `pageInfo.hasNextPage` says so.
- **Conditional requests.** Send `If-None-Match`/`If-Modified-Since`; a `304` costs no rate limit.
- **Exponential backoff.** Retry with a doubling, capped delay; honor `Retry-After` and `x-ratelimit-reset` over your own schedule.
- **Caches.** Cache anything fetched twice in a run or across runs (never in release or attested jobs, see `slsa.md`).
- **Change detection.** Skip the call when nothing changed: compare the desired state with what you already read before writing.
- **One read, at most one write** per run is the target for labelers and commenters.
- **Report the count.** Every script that calls the API counts its calls and exposes them as the `api-calls` output; workflows pass that to the `api-budget` action (`docs/api-budget.md`).

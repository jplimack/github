ACTIONLINT_VERSION ?= 1.7.12
RENOVATE_VERSION ?= 45.4.0
GO ?= go
NPX ?= npx

.DEFAULT_GOAL := help
.PHONY: help lint-install lint lint-actions lint-shell test check check-tests check-policy check-docs check-workflow-budget check-callers validate-renovate

## Help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "%-20s %s\n", $$1, $$2}'

## Lint
lint-install: ## Install actionlint if missing; shellcheck must already be present
	command -v actionlint >/dev/null 2>&1 || $(GO) install github.com/rhysd/actionlint/cmd/actionlint@v$(ACTIONLINT_VERSION)
	command -v shellcheck >/dev/null 2>&1 || { echo "shellcheck is required (brew install shellcheck)" >&2; exit 1; }

lint: lint-actions lint-shell ## Run actionlint on workflows and shellcheck on shell scripts

lint-actions: ## Run actionlint with .github/actionlint.yaml (CI runs the same config through the actionlint workflow)
	actionlint

lint-shell: ## Run shellcheck on the shell scripts
	find scripts tests .github/actions -name '*.sh' -print0 | xargs -0 shellcheck

validate-renovate: ## Validate renovate.json and the shared presets default.json and go.json
	$(NPX) --yes --package renovate@$(RENOVATE_VERSION) -- renovate-config-validator --strict renovate.json default.json go.json

## Test
test: ## Run the shell tests
	scripts/run-tests.sh

## Repo checks
check: check-tests check-policy check-docs check-workflow-budget check-callers ## Run every repo check

check-tests: ## Fail if a workflow or action has no tests wired into ci.yaml
	scripts/check-tests.sh

check-policy: ## Fail on unpinned actions, missing permissions or hardcoded runners
	scripts/check-policy.sh

check-docs: ## Fail if a workflow or action has no docs page or README entry
	scripts/check-docs.sh

check-workflow-budget: ## Fail if a CI workflow references too many reusable workflows (GitHub allows 50)
	scripts/check-workflow-budget.sh

check-callers: ## Fail if a real caller's workflow inputs no longer match the reusable workflows (tests/callers)
	scripts/check-callers.sh

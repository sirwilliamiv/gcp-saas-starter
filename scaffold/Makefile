# __APP_NAME__ — generated project Makefile.
# Operates on the GENERATED app (not the template repo).

SHELL := /bin/bash
.DEFAULT_GOAL := help

APP := __APP_NAME__
PORTFOLIO := .ops/portfolio.json
REGISTRY_BUCKET := gs://founder-ops-registry
ENV ?= dev

.PHONY: help build validate portfolio-register deploy destroy

help: ## Show this help
	@echo "__APP_NAME__ — targets:"
	@echo
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo "Deploy to an env:  make deploy ENV=dev"

build: ## Build all workspace packages (pnpm -r build)
	pnpm -r build

validate: ## Typecheck + terraform validate + portfolio schema validate
	pnpm run validate

portfolio-register: ## Validate portfolio.json against schema, then upload to the founder-ops registry
	node schema/validate-portfolio.mjs $(PORTFOLIO)
	gcloud storage cp $(PORTFOLIO) $(REGISTRY_BUCKET)/$(APP).json

deploy: ## Build + deploy api & web to Cloud Run for ENV (default dev). Usage: make deploy ENV=dev
	./deploy.sh $(ENV)

destroy: ## (guarded) Refuses unless DESTROY_OK=true
	@if [ "$(DESTROY_OK)" != "true" ]; then \
		echo "error: refusing to destroy. Re-run with DESTROY_OK=true to confirm." >&2; \
		exit 1; \
	fi
	@echo "error: no destroy actions are defined for this app. Use terraform with DESTROY_OK=true if intended." >&2
	@exit 1

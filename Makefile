# gcp-saas-starter — template repo Makefile
# This Makefile operates on the TEMPLATE itself (not a generated project).
# Generated projects ship their own Makefile (owned by scaffold-integration).

SHELL := /bin/bash
.DEFAULT_GOAL := help

# Prefer terraform, fall back to tofu (HCL is identical).
TF := $(shell command -v terraform 2>/dev/null || command -v tofu 2>/dev/null)
TOKENS_FILE := scaffold/.tokens.json
GENERATOR := bin/new-project.sh

.PHONY: help new fmt validate destroy bootstrap-migrate-state

help: ## Show this help
	@echo "gcp-saas-starter — template targets:"
	@echo
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo "Generate a new project:  make new"

new: ## Print how to generate a new project from scaffold/
	@echo "Run the generator like:"
	@echo
	@echo "  $(GENERATOR) <app-name> \\"
	@echo "      [--prefix P] [--region R] \\"
	@echo "      [--github-owner O] [--github-repo Rname] [--dest DIR]"
	@echo
	@echo "Example:"
	@echo "  $(GENERATOR) demo-app --github-owner billyorg --github-repo demo-app"

fmt: ## Format Terraform/OpenTofu across the repo
	@if [ -n "$(TF)" ]; then \
		echo ">> $(TF) fmt -recursive terraform"; \
		$(TF) fmt -recursive terraform || true; \
	else \
		echo "error: neither terraform nor tofu found on PATH" >&2; \
		exit 1; \
	fi

validate: ## Lint the scaffold token manifest (template-level validate)
	@echo ">> validating $(TOKENS_FILE)"
	@test -f "$(TOKENS_FILE)" || { echo "error: missing $(TOKENS_FILE)" >&2; exit 1; }
	@for tok in __APP_NAME__ __PROJECT_PREFIX__ __REGION__ __GITHUB_OWNER__ __GITHUB_REPO__; do \
		grep -q "$$tok" "$(TOKENS_FILE)" || { echo "error: $(TOKENS_FILE) missing required token $$tok" >&2; exit 1; }; \
	done
	@test -x "$(GENERATOR)" || { echo "error: $(GENERATOR) is not executable" >&2; exit 1; }
	@echo "OK: token manifest present with all required tokens; generator is executable."

bootstrap-migrate-state: ## Migrate bootstrap local state into GCS: make bootstrap-migrate-state BUCKET=<prefix>-dev-tfstate
	@if [ -z "$(BUCKET)" ]; then \
		echo "error: BUCKET is required, e.g. make bootstrap-migrate-state BUCKET=myapp-dev-tfstate" >&2; \
		exit 1; \
	fi
	@if [ -z "$(TF)" ]; then \
		echo "error: neither terraform nor tofu found on PATH" >&2; \
		exit 1; \
	fi
	@printf 'terraform {\n  backend "gcs" {\n    bucket = "%s"\n    prefix = "bootstrap"\n  }\n}\n' "$(BUCKET)" \
		> terraform/bootstrap/backend_override.tf
	@echo ">> wrote terraform/bootstrap/backend_override.tf (bucket=$(BUCKET))"
	cd terraform/bootstrap && $(TF) init -migrate-state
	@echo ">> bootstrap state now lives in gs://$(BUCKET)/bootstrap. Run this ONCE, right after the first apply creates the buckets."

destroy: ## (guarded) Refuses unless DESTROY_OK=true
	@if [ "$(DESTROY_OK)" != "true" ]; then \
		echo "error: refusing to destroy. Re-run with DESTROY_OK=true to confirm." >&2; \
		exit 1; \
	fi
	@echo "error: no destroy actions are defined in the template Makefile." >&2
	@exit 1

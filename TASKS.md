# TASKS — file ownership matrix (single owner per path)

A subagent may ONLY create/edit files under its owned paths. To change an unowned file,
write `.workflow/integration-requests/<agent>.md`; the coordinator applies it between waves.

| Path | Owner |
|---|---|
| `README.md`, `TASKS.md`, `ACCEPTANCE.md`, `.workflow/**` | coordinator |
| `schema/portfolio.schema.json` (FROZEN) | coordinator (read-only to others) |
| `bin/new-project.sh`, `Makefile`, `package.json`, `pnpm-workspace.yaml`, `.gitignore`, `scaffold/.tokens.json` | repo-scaffold |
| `terraform/modules/project/**`, `terraform/modules/state-backend/**`, `terraform/modules/artifact-registry/**` | terraform-foundation |
| `terraform/modules/service-account/**`, `terraform/modules/cloud-run-service/**`, `terraform/modules/secret/**` | terraform-runtime |
| `terraform/bootstrap/**`, `terraform/envs/**` | terraform-env-wiring |
| `scaffold/apps/api/**`, `scaffold/packages/shared/**` | app-api |
| `scaffold/apps/web/**`, `scaffold/apps/db/**` | app-web-db |
| `bin/secrets/**`, `scaffold/.env.example`, `scaffold/.env.deploy.example` | secrets-workflow |
| `schema/validate-portfolio.mjs`, `scaffold/.ops/portfolio.json` | portfolio-contract |
| `scaffold/cloudbuild.api.yaml`, `scaffold/cloudbuild.web.yaml`, `scaffold/deploy.sh`, `scaffold/.github/workflows/ci.yml`, `scaffold/pnpm-workspace.yaml`, `scaffold/package.json`, `scaffold/Makefile` | scaffold-integration |

## Waves
- Wave 0 (coordinator, DONE): skeleton, decisions.md, schema, TASKS, ACCEPTANCE.
- Wave 1 (parallel): repo-scaffold, portfolio-contract, terraform-foundation, app-api, app-web-db, secrets-workflow.
- Wave 2 (parallel, after contracts frozen): terraform-runtime, terraform-env-wiring, scaffold-integration.
- Wave 3 (coordinator): validate, generator proof, docker proof, dev deploy (create_projects=false), registry upload, acceptance table.

## Each agent returns
files changed · commands run · tests passed · assumptions · open integration requests · risks/blockers.
Written to `.workflow/agent-reports/<agent>.md`.

# Agent report — scaffold-integration (Wave 2)

## Files changed (all under owned paths)
- `scaffold/pnpm-workspace.yaml` — workspace globs `apps/*`, `packages/*`.
- `scaffold/package.json` — root workspace, private, `name: __APP_NAME__`,
  `packageManager: pnpm@10`, `engines.node >=20`. Scripts: `build` (`pnpm -r build`),
  `typecheck`, `lint` (optional, `--if-present`), `validate` (= typecheck +
  terraform validate + portfolio validate), `validate:terraform`
  (`tofu`/`terraform validate -backend=false` in `terraform/envs/dev`, skips
  gracefully if dir or tool absent), `validate:portfolio`
  (`node schema/validate-portfolio.mjs .ops/portfolio.json`), `portfolio-register`.
- `scaffold/Makefile` — targets `help/build/validate/portfolio-register/deploy`
  plus a guarded `destroy` (refuses unless `DESTROY_OK=true`; no default destroy).
  `validate` runs `pnpm run validate`; `portfolio-register` =
  `node schema/validate-portfolio.mjs .ops/portfolio.json && gcloud storage cp
  .ops/portfolio.json gs://founder-ops-registry/__APP_NAME__.json`; `deploy` =
  `./deploy.sh $(ENV)` (default `ENV=dev`).
- `scaffold/cloudbuild.api.yaml` — docker build `-f apps/api/Dockerfile .` (root
  context), image `${_REGION}-docker.pkg.dev/${PROJECT_ID}/app/__APP_NAME__-api`,
  tags `:latest` and `:${SHORT_SHA}`, `_REGION` substitution, `CLOUD_LOGGING_ONLY`.
- `scaffold/cloudbuild.web.yaml` — same shape for `__APP_NAME__-web`; passes
  `--build-arg NEXT_PUBLIC_API_URL=${_NEXT_PUBLIC_API_URL}` (Next.js bakes
  `NEXT_PUBLIC_*` at build time).
- `scaffold/deploy.sh` — strict bash (`set -euo pipefail`), usage
  `./deploy.sh <dev|staging|prod>`, sources `.env.deploy`, builds both images via
  `gcloud builds submit --config cloudbuild.*.yaml` (Artifact Registry), runs
  `prisma migrate deploy` against `DATABASE_DIRECT_URL` pulled from Secret Manager
  BEFORE deploying, deploys api+web to Cloud Run with `--set-secrets`
  (`DATABASE_URL`/`DATABASE_DIRECT_URL` from `__APP_NAME__-database-url` /
  `__APP_NAME__-database-direct-url`), `--allow-unauthenticated`, scaling per env
  (prod `min=1`, else `min=0`, max default 4), `/readyz` health-check loop on both
  services. No secret values printed; sets `CLOUDSDK_CORE_PROJECT`; `.trim()`s the
  Secret Manager value before use.
- `scaffold/.github/workflows/ci.yml` — `on: push(main)/pull_request`,
  concurrency `cancel-in-progress`. `validate` job (pnpm install/build/validate).
  `deploy` job gated on push-to-main, uses WIF
  (`google-github-actions/auth` with `workload_identity_provider` +
  `service_account` from repo secrets), `id-token: write`, runs
  `scaffold/deploy.sh dev`.
- `.workflow/integration-requests/scaffold-integration.md` — request to
  repo-scaffold to copy `schema/` into the generated project root.

## Commands run (syntax checks only — these files touch real cloud)
- `bash -n deploy.sh` → OK.
- `node` JSON.parse of `package.json` → OK; scripts/keys verified.
- YAML parse via PyYAML (installed in sandbox-disabled scratch) of all 4 YAML
  files → all parse; cloudbuild keys = substitutions/images/options/steps; ci.yml
  keys = name/on/concurrency/jobs.
- `validate:terraform` inline script dry-run → skips gracefully when
  `terraform/envs/dev` absent.
- Token audit: only `__APP_NAME__`, `__PROJECT_PREFIX__`, `__REGION__` appear in
  my files (all frozen tokens). `chmod +x deploy.sh`.

## Tests passed
- bash syntax: deploy.sh clean.
- JSON: package.json valid.
- YAML: cloudbuild.api/web, ci.yml, pnpm-workspace all valid.
- No stray/unknown generation tokens.

## Assumptions
- Both Dockerfiles (owned by app-api / app-web-db) build from the REPO ROOT
  context and reference `apps/<svc>/Dockerfile` via `-f`; cloudbuild passes `.`
  as context accordingly. Confirmed by reading the Dockerfiles' COPY paths.
- Workspace package names are `@__APP_NAME__/{api,web,db,shared}` and the db
  package exposes `db:migrate:deploy` (`prisma migrate deploy`). Confirmed from
  the existing `package.json` files.
- Runtime DB env vars consumed by the API are `DATABASE_URL` (pooled) and
  `DATABASE_DIRECT_URL` (direct) — confirmed in `apps/api/src/env.ts`.
- CI deploy targets `dev`; staging/prod deploys are run via `make deploy ENV=...`
  / manual `./deploy.sh`. WIF provider + deploy SA supplied as repo secrets
  (`GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_DEPLOY_SERVICE_ACCOUNT`).
- The generated app runs `node schema/validate-portfolio.mjs` from its own root,
  so `schema/` must exist in the generated tree (see open request below).

## Open integration requests
- → repo-scaffold: ensure `bin/new-project.sh` copies `schema/`
  (`validate-portfolio.mjs` + `portfolio.schema.json`) into the generated project
  root, since those paths live outside `scaffold/` and are not mine to place.
  Without it, `make validate` / `make portfolio-register` /
  `pnpm run validate` fail in generated apps. Filed at
  `.workflow/integration-requests/scaffold-integration.md`.

## Risks / blockers
- No local `terraform`/`tofu` and no `terraform/envs/dev` in the template tree, so
  `validate:terraform` is skip-safe by design; full validation happens in Wave 3
  against the generated tree.
- YAML/shell were syntax-checked only (no real Cloud Build/Run/Secret Manager
  calls, per task constraint). End-to-end deploy proof is Wave 3.
- `shellcheck` not installed locally; `bash -n` passed. deploy.sh avoids
  printing secrets and trims the Secret Manager value.
- Scope kept to Phase 1 only: no console/budgets/billing/ops/Twilio/Resend/KMS/
  PubSub/Scheduler/Neon automation introduced.

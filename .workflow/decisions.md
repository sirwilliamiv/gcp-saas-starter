# FROZEN CONTRACTS — gcp-saas-starter (Wave 0)

These are frozen as of Wave 0. After freeze, no agent may change a contract directly.
To change one, write `.workflow/integration-requests/<agent>.md` and the coordinator applies it.

## Scope (binding)
- Implement **exactly Phase 1 + Phase 2**. Everything else (portfolio console, budgets/Budget API,
  billing export, ops actions, Twilio/Resend/KMS/PubSub/Scheduler provisioning, Recommender,
  deep Neon automation) is **FORBIDDEN scope** this pass — not deferred, forbidden. Do not create
  stubs for them either.
- Stop after Phase 2.

## Shared constants
- Default region: `us-central1`
- Artifact Registry repo name: `app`  (i.e. `us-central1-docker.pkg.dev/<project>/app/<service>`)
- Container registry: Artifact Registry ONLY (never gcr.io)
- `managed_by` label value: `gcp-saas-starter`
- Standard labels on EVERY GCP resource: `{ app, env, owner, managed_by }`
- Environments: `dev | staging | prod`
- Scaling defaults: prod `min_instances=1`; dev/staging `min_instances=0`. `max_instances` default 4.
- Health endpoint path: `/readyz`  (NEVER `/healthz` — GFE intercepts it)
- Default service names: `<app>-api`, `<app>-web`
- Cloud Run ports: api `8080`, web `3000`
- Secret naming in Secret Manager: `<app>-<key>` (lowercase, hyphenated). e.g. `demo-app-database-url`
- Runtime secrets are passed to Cloud Run as Secret Manager references (`--set-secrets`), never plaintext env.

## Generation tokens (scaffold/.tokens.json)
requiredTokens: `__APP_NAME__`, `__PROJECT_PREFIX__`, `__REGION__`, `__GITHUB_OWNER__`, `__GITHUB_REPO__`
- `__APP_NAME__`   → e.g. `demo-app` (kebab, used in service/secret/label names)
- `__PROJECT_PREFIX__` → e.g. `demo-app` (GCP project id prefix → `<prefix>-dev|staging|prod`)
- `__REGION__`     → e.g. `us-central1`
- `__GITHUB_OWNER__` / `__GITHUB_REPO__` → for WIF + ci.yml
- `bin/new-project.sh` MUST fail (exit non-zero) if any `__...__` token remains after generation.

## Secrets contract (CRITICAL)
- Terraform owns: Secret Manager secret **CONTAINER + accessor IAM only**. NEVER a `google_secret_manager_secret_version`.
- 1Password owns the VALUES. `bin/secrets/push-gcp.sh` reads from `op` and creates new SM versions.
- Secret values must NEVER be: committed, echoed, printed, written to disk, or passed through Terraform/tfvars/tfstate.
- After any terraform op, coordinator runs: `terraform state pull` must NOT contain DATABASE_URL value,
  DATABASE_DIRECT_URL value, API keys, OAuth secrets, Stripe/Twilio/Resend keys, or any op value.
- All secret scripts: strict bash (`set -euo pipefail`), no `set -x`, fail closed.

## Destroy guard (CRITICAL)
- No destructive command runs unless env `DESTROY_OK=true`.
- Generated `Makefile` ships NO default `destroy` target (a guarded `destroy` target may exist but must
  require `DESTROY_OK=true` or refuse).
- Terraform: `lifecycle { prevent_destroy = true }` on projects and tfstate buckets.

## Terraform module input names (FROZEN — agents must use exactly these)

### module `project`
inputs: `project_id` (string), `create_project` (bool, default false), `org_id` (string, optional),
        `folder_id` (string, optional), `billing_account` (string), `app` (string), `env` (string),
        `owner` (string), `activate_apis` (list(string)), `labels` (map(string), optional merge)
outputs: `project_id`
- When `create_project=false`: do NOT create the project; only enable APIs + (no destroy of project).
- `prevent_destroy` on the project resource when created.

### module `state-backend`
inputs: `project_id`, `bucket_name`, `location` (default `US`), `labels`
outputs: `bucket_name`
- Versioning enabled; `prevent_destroy=true`; uniform bucket-level access.

### module `artifact-registry`
inputs: `project_id`, `location` (region), `repository_id` (default `app`), `labels`
outputs: `repository_id`, `registry_host` (e.g. `us-central1-docker.pkg.dev`)

### module `service-account`
inputs: `project_id`, `account_id`, `display_name`, `roles` (list(string), project-level role grants),
        `wif` (object, optional: { pool_id, provider_id, github_owner, github_repo }), `labels`
outputs: `email`, `wif_provider` (optional)

### module `secret`
inputs: `project_id`, `secret_id`, `accessor_sa_email` (string), `labels`
outputs: `secret_id`
- Creates `google_secret_manager_secret` (container) + `google_secret_manager_secret_iam_member`
  (role `roles/secretmanager.secretAccessor` for `accessor_sa_email`). NO version resource.

### module `cloud-run-service`
inputs: `project_id`, `region`, `service_name`, `image`, `port` (number),
        `cpu` (string, default "1"), `memory` (string, default "512Mi"),
        `min_instances` (number), `max_instances` (number, default 4),
        `concurrency` (number, default 80), `timeout_seconds` (number, default 300),
        `allow_unauthenticated` (bool, default true), `service_account_email` (string),
        `env` (map(string)), `secrets` (map(string): ENV_VAR => secret_id),
        `streaming` (bool, default false), `labels` (map(string))
outputs: `url`
- `streaming=true` → second-gen execution env + session affinity + `timeout_seconds` honored (long).
- secrets wired via `value_source.secret_key_ref` (version `latest`).

## Portfolio contract
- Canonical JSON Schema: `schema/portfolio.schema.json` (written in Wave 0, treat as READ-ONLY).
- Generated file: `scaffold/.ops/portfolio.json` (must validate against the schema).
- Service names in portfolio.json are the ACTUAL Cloud Run service names (`<app>-api`, `<app>-web`).
- `make portfolio-register`: validate against schema, then upload to `gs://founder-ops-registry/<app>.json`.

## Scaffold app conventions
- pnpm workspace (`pnpm@10`), monorepo: `apps/api` (Express+TS ESM), `apps/web` (Next.js 15 standalone),
  `apps/db` (Prisma), `packages/shared`.
- Node 20 in Docker (`node:20-alpine`), openssl installed (Prisma), non-root user, listens on `$PORT`.
- ESM: relative imports use `.js` extension.
- API: `app.set('trust proxy', 1)`, `app.set('etag', false)`, global `Cache-Control: no-store`
  middleware, CORS with explicit `allowedMethods`, `/readyz` returns 200 JSON. Env loader `.trim()`s
  secret values. Structured logger in `packages/shared`.
- DB: `DATABASE_URL` (pooled) + `DATABASE_DIRECT_URL` (direct, for migrations). `prisma migrate deploy`
  on deploy. Non-blocking Prisma warmup (fire-and-forget) — documented/implemented in shared layer.
- web Dockerfile threads `NEXT_PUBLIC_*` via ARG → build-arg → runtime.
- `.env.example` has secret SLOTS for Stripe/Twilio/Resend/Google-OAuth/Gemini (Vertex AI endpoint) —
  NO provisioning, just placeholders + comments.
- `make validate` (generated app) = lint/typecheck + `tofu validate` (or `terraform validate`) — must pass locally.

## Toolchain present on this machine
node v22 (local), pnpm 10.7.1, docker 29, gcloud 543, op (1Password CLI) 2.32, OpenTofu (installing).
Use `tofu` if `terraform` is absent (HCL is identical). Scripts should prefer `terraform` and fall back to `tofu`.

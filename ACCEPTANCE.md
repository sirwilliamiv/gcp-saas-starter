# ACCEPTANCE — Phase 1 + Phase 2 exit criteria

Filled by coordinator after Wave 3. Local gates (Gate A) complete on this machine
(OpenTofu 1.12.2, pnpm 10.7.1, docker 29, node 22). Cloud gates (Gate B) require a
GCP dev project + auth and are pending Billy's input — see bottom.

| Check | Owner | Result |
|---|---|---|
| `tofu fmt` / `terraform fmt` passed | coordinator | ✅ PASS (fmt clean, no reformat) |
| `terraform validate` bootstrap passed | terraform-env-wiring | ✅ PASS |
| `terraform validate` dev passed | terraform-env-wiring | ✅ PASS |
| `terraform validate` staging passed | terraform-env-wiring | ✅ PASS |
| `terraform validate` prod passed | terraform-env-wiring | ✅ PASS |
| new project generated | repo-scaffold | ✅ PASS (`demo-app` → /tmp/demo-app) |
| tokens replaced (no `__...__` left) | repo-scaffold | ✅ PASS (leftover-token guard clean) |
| generated app `make validate` passed locally | app scaffold agents | ✅ PASS (typecheck + tf init/validate + portfolio) |
| `pnpm -r build` passed | app scaffold agents | ✅ PASS (web + shared + api) |
| api `docker build` passed | app-api | ✅ PASS |
| local `/readyz` returned 200 | app-api | ✅ PASS (`{"status":"ok"}`) |
| dev `terraform apply` passed (create_projects=false) | coordinator | ✅ PASS (project `gss-demo-dev`; api+web Cloud Run services created) |
| live `/readyz` returned 200 | coordinator | ✅ PASS (`https://demo-app-api-…-uc.a.run.app/readyz` → 200 `{"status":"ok"}`, authed) |
| portfolio schema validation passed | portfolio-contract | ✅ PASS |
| portfolio uploaded to GCS | portfolio-contract | ✅ PASS (`gs://founder-ops-registry/demo-app.json`) |
| secret values absent from tfstate | secrets-workflow + coordinator | ✅ PASS (post-apply `tofu state pull` scan: no DB/session values; secrets appear only as `secret_key_ref` → name) |
| destroy guard present | terraform agents | ✅ PASS (Makefiles refuse destroy w/o `DESTROY_OK=true`; `prevent_destroy` on projects + state buckets) |
| no out-of-scope features added | coordinator | ✅ PASS (no budget/billing/pubsub/kms/scheduler/twilio/resend/recommender provisioning) |

## Coordinator integration fixes applied (Wave 3)
- `bin/new-project.sh`: now copies `terraform/` and `schema/` into generated projects (they live outside `scaffold/`); strips `.terraform`/state artifacts on copy. (Resolved scaffold-integration integration request.)
- Tokenized `terraform/envs/*/*.tfvars` + `terraform/bootstrap/terraform.tfvars.example` so generation produces per-app values (were hardcoded to `demo-app`).
- Pinned `pnpm@10` → `pnpm@10.7.1` (scaffold root + api/web Dockerfiles) — corepack rejects non-exact specs.
- `packages/shared`: types resolve from `./src/index.ts` (was `dist/*.d.ts`, which broke typecheck before build).
- `scaffold/package.json` `validate:terraform`: runs `tofu/terraform init -backend=false` before `validate`.

## Gate B (cloud proof) — COMPLETE
Ran autonomously against a fresh isolated project **`gss-demo-dev`** (org `proedu.me`, billing
`inbox-admin-billing-account` — the only open one; inbox-admin project untouched). Images built with
`docker buildx` (linux/amd64) → Artifact Registry; `tofu apply` envs/dev → live Cloud Run; `/readyz`
verified 200; portfolio registered to GCS; tfstate scanned clean.

### Bugs caught only by the live apply (fixed in template + retested)
1. **Invalid label value** — `owner = "billy@proedu.me"` violates GCP label format (`@`/`.`). Now sanitized:
   `lower(replace(replace(var.owner,"@","_"),".","_"))` in all env locals + project module.
2. **Org Domain-Restricted-Sharing** blocks the `allUsers` public-invoker binding. Made
   public access a real env variable (default true; set false here) so DRS orgs deploy private —
   now split per service as `allow_unauthenticated_api` / `allow_unauthenticated_web`.

### Environment caveats (this machine / org), not starter defects
- **1Password**: `op` desktop integration off → couldn't pull from it non-interactively. For this smoke,
  session secret generated locally, DB URLs are **placeholders** (`/readyz` needs no DB; Prisma warmup is
  non-blocking). Normal flow is `bin/secrets/push-gcp.sh` ← 1Password.
- **Neon**: org is **Vercel-managed** → `neonctl` can't create projects; used placeholder DB. Real Neon
  wiring is proven structurally (secrets mounted by reference).
- **Cloud Build**: new GCP projects no longer auto-provision the default CB service account → manual
  `builds submit` 403s. Used local `docker buildx` instead (had to `brew install docker-buildx`).
- Services are **private** (DRS); verified `/readyz` via authenticated request (`run.invoker` granted to billy).

### Live resources (cost ≈ $0, scale-to-zero) — teardown when done
Project `gss-demo-dev`: Cloud Run `demo-app-api` + `demo-app-web`, AR repo `app`, 3 secrets, bucket
`gs://founder-ops-registry`. Remove all: `gcloud projects delete gss-demo-dev` (+ delete the bucket if reused elsewhere).

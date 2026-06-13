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
| dev `terraform apply` passed (create_projects=false) | coordinator | ⏳ PENDING — Gate B (needs dev project + auth) |
| live `/readyz` returned 200 | coordinator | ⏳ PENDING — Gate B |
| portfolio schema validation passed | portfolio-contract | ✅ PASS |
| portfolio uploaded to GCS | portfolio-contract | ⏳ PENDING — Gate B (needs `gs://founder-ops-registry`) |
| secret values absent from tfstate | secrets-workflow + coordinator | ✅ PASS (structural: zero `google_secret_manager_secret_version` resources; Terraform owns containers + IAM only. Re-run after Gate B apply.) |
| destroy guard present | terraform agents | ✅ PASS (Makefiles refuse destroy w/o `DESTROY_OK=true`; `prevent_destroy` on projects + state buckets) |
| no out-of-scope features added | coordinator | ✅ PASS (no budget/billing/pubsub/kms/scheduler/twilio/resend/recommender provisioning) |

## Coordinator integration fixes applied (Wave 3)
- `bin/new-project.sh`: now copies `terraform/` and `schema/` into generated projects (they live outside `scaffold/`); strips `.terraform`/state artifacts on copy. (Resolved scaffold-integration integration request.)
- Tokenized `terraform/envs/*/*.tfvars` + `terraform/bootstrap/terraform.tfvars.example` so generation produces per-app values (were hardcoded to `demo-app`).
- Pinned `pnpm@10` → `pnpm@10.7.1` (scaffold root + api/web Dockerfiles) — corepack rejects non-exact specs.
- `packages/shared`: types resolve from `./src/index.ts` (was `dist/*.d.ts`, which broke typecheck before build).
- `scaffold/package.json` `validate:terraform`: runs `tofu/terraform init -backend=false` before `validate`.

## Gate B (cloud proof) — pending inputs
Needs: (1) an existing safe **dev GCP project id** (`create_projects=false`), (2) active `gcloud auth` + `op signin`,
(3) a Neon dev `DATABASE_URL`/`DATABASE_DIRECT_URL` (or skip migrate for the smoke), (4) the `gs://founder-ops-registry` bucket.
Then: push secrets via `bin/secrets/push-gcp.sh`, `tofu apply` envs/dev, curl live `/readyz`, `make portfolio-register`, re-run the tfstate secret-leak scan.

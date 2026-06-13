# Agent report: terraform-env-wiring

## Scope
Wave 2. Composed the frozen modules into `terraform/bootstrap` and `terraform/envs/{dev,staging,prod}`.
Phase 1 only — no console/budgets/billing/ops/PubSub/Scheduler/KMS/Twilio/Resend/Recommender/Neon.

## Files changed (all under owned paths)
- `terraform/bootstrap/versions.tf` — google ~>6.0, `backend "local"` + migration comment to GCS.
- `terraform/bootstrap/variables.tf` — project_prefix, create_projects(bool, default false), org_id, folder_id, billing_account, owner, region(default us-central1), github_owner, github_repo, app.
- `terraform/bootstrap/main.tf` — `for_each` over [dev,staging,prod] calling modules: project (create_project=var.create_projects, project_id="${prefix}-${env}", activate_apis=[run,cloudbuild,artifactregistry,secretmanager,iam,serviceusage,storage].googleapis.com), state-backend (bucket "${prefix}-${env}-tfstate"), artifact-registry (repository_id="app"), service-account runtime "${app}-run" (roles run.invoker + secretmanager.secretAccessor), service-account deploy "${app}-deploy" (roles run.admin, artifactregistry.writer, cloudbuild.builds.editor, iam.serviceAccountUser, secretmanager.secretAccessor + WIF), secret CONTAINERS for keys database-url/database-direct-url/session-secret named `<app>-<key>` with runtime SA as accessor.
- `terraform/bootstrap/outputs.tf` — project_ids, state_buckets, registry_hosts, runtime_sa_emails, deploy_sa_emails, deploy_wif_providers (all per-env maps).
- `terraform/bootstrap/terraform.tfvars.example` — create_projects=false, placeholder ids, no secret values.
- `terraform/envs/{dev,staging,prod}/versions.tf` — google ~>6.0.
- `terraform/envs/{dev,staging,prod}/backend.tf` — `backend "gcs"` with prefix `envs/<env>`; bucket left blank (supplied via `-backend-config`) so `tofu validate -backend=false` passes. Bucket = `<prefix>-<env>-tfstate` documented in comment.
- `terraform/envs/{dev,staging,prod}/variables.tf` — project_id, region, app, env, owner, runtime_service_account_email, api_image, web_image, min_instances, max_instances(default 4), web_public_api_url.
- `terraform/envs/{dev,staging,prod}/main.tf` — provider google(project,region); module cloud-run-service for api (port 8080) and web (port 3000); api secrets map ENV=>`<app>-<key>` (DATABASE_URL/DATABASE_DIRECT_URL/SESSION_SECRET); web env NEXT_PUBLIC_API_URL defaults to module.api.url; runtime SA email via var.
- `terraform/envs/{dev,staging,prod}/outputs.tf` — api_url, web_url.
- `terraform/envs/{dev,staging,prod}/<env>.tfvars` — placeholder project_id/images; **prod min_instances=1, dev/staging=0**; max_instances=4.

## Commands run
- `tofu init -backend=false && tofu validate` in bootstrap + each env dir → all **Success! The configuration is valid.** (exit 0).
- `tofu fmt -recursive` → reformatted bootstrap/main.tf (wif block alignment); recheck clean.
- Cleaned `.terraform/` + lock artifacts after validation.
- Secret-value scan (`secret_version|password=|postgres://|sk_live|sk_test`) → NONE FOUND.

## Tests passed
- bootstrap: validate OK
- envs/dev: validate OK
- envs/staging: validate OK
- envs/prod: validate OK
- No `google_secret_manager_secret_version` anywhere (containers + IAM only).

## Assumptions
- All runtime modules (service-account, cloud-run-service, secret) and foundation modules were present and match the frozen input/output names exactly — verified before validating.
- WIF pool/provider ids set to `${app}-gh-pool` / `${app}-gh-provider` (contract didn't fix these names; module owns pool/provider creation).
- Env `main.tf`/`variables.tf`/`outputs.tf`/`versions.tf` are identical across the three envs; only `backend.tf` prefix and `<env>.tfvars` (esp. min_instances) differ.
- GCS backend bucket supplied at `tofu init` time via `-backend-config="bucket=<prefix>-<env>-tfstate"` (kept out of HCL so `validate -backend=false` works and bucket stays var-driven).
- Placeholder app/prefix = `demo-app`, owner = billy@proedu.me in example/tfvars files (generator replaces tokens).

## Open integration requests
None.

## Risks / blockers
- None blocking. Coordinator re-validates in Wave 3 with real module graph; if any module's optional defaults change, only `validate` would catch it — current run is clean.

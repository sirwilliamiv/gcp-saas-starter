# Agent report — terraform-runtime

## Files changed (all under owned paths)
- `terraform/modules/service-account/{versions,variables,main,outputs}.tf`
- `terraform/modules/secret/{versions,variables,main,outputs}.tf`
- `terraform/modules/cloud-run-service/{versions,variables,main,outputs}.tf`

## Module summaries

### service-account
- `google_service_account` (account_id, display_name).
- `google_project_iam_member` for each role in `var.roles` (for_each over toset).
- Optional WIF (`var.wif` object {pool_id, provider_id, github_owner, github_repo}): creates
  `google_iam_workload_identity_pool` + `google_iam_workload_identity_pool_provider` (GitHub OIDC,
  issuer `https://token.actions.githubusercontent.com`, attribute_condition restricting to
  `<github_owner>/<github_repo>`), and `google_service_account_iam_member` granting
  `roles/iam.workloadIdentityUser` to the repo's principalSet.
- Outputs: `email`, `wif_provider` (null when wif unset).
- Frozen inputs used verbatim: project_id, account_id, display_name, roles, wif, labels.

### secret (CONTAINER ONLY)
- `google_secret_manager_secret` (secret_id, replication.auto {}, labels).
- `google_secret_manager_secret_iam_member` granting `roles/secretmanager.secretAccessor` to
  `var.accessor_sa_email`.
- NO `google_secret_manager_secret_version` — verified by grep (only match in source tree is the
  explanatory comment in main.tf). No secret values anywhere.
- Output: `secret_id`. Frozen inputs: project_id, secret_id, accessor_sa_email, labels.

### cloud-run-service
- `google_cloud_run_v2_service`: container image, `ports.container_port = var.port`,
  `resources.limits {cpu, memory}`, `scaling {min_instance_count, max_instance_count}`,
  `max_instance_request_concurrency = var.concurrency`, `template.timeout = "<n>s"`,
  `service_account = var.service_account_email`.
- env: dynamic block over `var.env` (plaintext value) + dynamic block over `var.secrets`
  (`value_source.secret_key_ref {secret = <secret_id>, version = "latest"}`).
- `streaming=true` → `execution_environment = EXECUTION_ENVIRONMENT_GEN2` + `session_affinity = true`
  (GEN1 + affinity false otherwise). `timeout_seconds` always honored.
- `allow_unauthenticated=true` → `google_cloud_run_v2_service_iam_member` role `roles/run.invoker`
  member `allUsers` (count-gated).
- Output: `url` (service.uri). Frozen inputs used verbatim incl. defaults
  (cpu "1", memory "512Mi", max_instances 4, concurrency 80, timeout_seconds 300,
  allow_unauthenticated true, streaming false).

## Commands run
- `tofu init -backend=false && tofu validate` in all three modules → **Success, configuration is valid** (x3).
- `tofu fmt -recursive` → normalized whitespace alignment in service-account/variables.tf; re-validated clean.
- `grep -rn secret_manager_secret_version` → no resource in source (only comment); guard satisfied.
- Removed `.terraform/` + lock files after validation so init artifacts aren't committed.

## Tests passed
- All three modules: `tofu validate` clean.
- Destroy guard: not applicable to these modules (no projects/state buckets owned here).
- Secret-value guard: no version resource, no plaintext secret values; secrets referenced by id only.

## Assumptions
- Provider google `~> 6.0`; modules declare `required_providers` only (no provider config block), per instructions.
- `required_version = ">= 1.5"` to match sibling foundation modules.
- WIF attribute_condition pins to exactly `owner/repo`; standard GitHub OIDC attribute_mapping
  (google.subject=sub, attribute.actor, attribute.repository).
- `labels` on the Cloud Run service applied at both service and template level; secret/SA labels applied
  where the API supports them (SA has no labels arg, so var.labels reserved for future use there).
- Ingress set to `INGRESS_TRAFFIC_ALL` (default public-reachable); allow_unauthenticated controls IAM invoker.

## Open integration requests
- None. All work stayed within owned paths.

## Risks / blockers
- None. env-wiring (Wave 2) must pass `secrets` as `ENV_VAR => secret_id` (the SM secret_id, e.g.
  `demo-app-database-url`), and ensure the secret container exists before the run service references it
  (module ordering / depends_on lives in the env layer, not here).

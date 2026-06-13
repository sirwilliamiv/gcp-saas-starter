# Agent report: terraform-foundation

## Files changed (all under owned paths)
- terraform/modules/project/{versions,variables,main,outputs}.tf
- terraform/modules/state-backend/{versions,variables,main,outputs}.tf
- terraform/modules/artifact-registry/{versions,variables,main,outputs}.tf

## Module summaries
### project
- Inputs match FROZEN names exactly: `project_id`, `create_project` (default false), `org_id`, `folder_id`, `billing_account`, `app`, `env`, `owner`, `activate_apis`, `labels`.
- `google_project_service` via `for_each` over `activate_apis`, `disable_on_destroy=false`.
- `google_project` created only when `create_project=true` (count), with `org_id`/`folder_id`/`billing_account`, standard labels merged, `lifecycle { prevent_destroy = true }`.
- When `create_project=false`, no project resource is created; APIs target `var.project_id` directly.
- Output: `project_id`.

### state-backend
- Inputs: `project_id`, `bucket_name`, `location` (default `US`), `labels`.
- `google_storage_bucket` with `versioning.enabled=true`, `uniform_bucket_level_access=true`, `force_destroy=false`, labels, `lifecycle { prevent_destroy = true }`.
- Output: `bucket_name`.

### artifact-registry
- Inputs: `project_id`, `location`, `repository_id` (default `app`), `labels`.
- `google_artifact_registry_repository` format `DOCKER`, labels.
- Outputs: `repository_id`, `registry_host` = `"${var.location}-docker.pkg.dev"`.

## Provider / structure
- Each module declares `required_providers { google = { source = "hashicorp/google", version = "~> 6.0" } }` in `versions.tf`. No provider config block (root supplies it).
- No secret values, no `secret_version` resources, no forbidden-scope resources.

## Commands run
- Per module: `tofu init -backend=false` then `tofu validate`.

## Tests passed
- project: "Success! The configuration is valid."
- state-backend: "Success! The configuration is valid."
- artifact-registry: "Success! The configuration is valid."
- `.terraform`/lockfiles removed after validation.

## Assumptions
- Standard label set `{app, env, owner, managed_by=gcp-saas-starter}` is computed inside the `project` module (the only module given app/env/owner). state-backend and artifact-registry receive the full label map from the root via `labels` (per their FROZEN input lists, which do not include app/env/owner), matching decisions.md.
- `org_id`/`folder_id` defaulted to `null` (optional inputs).
- `force_destroy=false` on the state bucket to reinforce the destroy guard.

## Open integration requests
- None.

## Risks / blockers
- None. Root env-wiring (terraform-env-wiring) must pass the standard labels into state-backend/artifact-registry `labels` since those modules do not derive them.

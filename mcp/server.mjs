#!/usr/bin/env node
// MCP server for gcp-saas-starter. Gives Claude Code (or any MCP client)
// tools to generate a new GCP SaaS project from this template and stand up
// its infrastructure: scaffold generation, the full infra runbook, secrets
// preflight, and secret pushes (1Password -> Secret Manager).
//
// Register once (user scope) and every session can use it:
//   claude mcp add --scope user gcp-saas-starter -- node /Users/b/Desktop/code/gcp-saas-starter/mcp/server.mjs

import { execFile } from "node:child_process";
import { fileURLToPath } from "node:url";
import { dirname, resolve } from "node:path";
import { promisify } from "node:util";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";

const execFileP = promisify(execFile);
const REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");

const server = new McpServer({ name: "gcp-saas-starter", version: "1.0.0" });

function text(s) {
  return { content: [{ type: "text", text: s }] };
}

async function runScript(script, args) {
  try {
    const { stdout, stderr } = await execFileP(script, args, {
      cwd: REPO_ROOT,
      timeout: 120_000,
      maxBuffer: 4 * 1024 * 1024,
    });
    return text([stdout, stderr].filter(Boolean).join("\n--- stderr ---\n"));
  } catch (err) {
    return {
      ...text(
        `exit ${err.code ?? "?"}: ${err.message}\n${err.stdout ?? ""}\n${err.stderr ?? ""}`.trim()
      ),
      isError: true,
    };
  }
}

// ---------------------------------------------------------------------------
// template_info — what the starter provides, naming conventions, IAM model.
// ---------------------------------------------------------------------------
server.registerTool(
  "template_info",
  {
    description:
      "Describe what the gcp-saas-starter template provides: repo layout, terraform modules, service-account/secret/bucket naming conventions, and the IAM + WIF security model. Call this first when planning a new project that needs GCP infra.",
  },
  async () =>
    text(`gcp-saas-starter — template at ${REPO_ROOT}

WHAT IT STANDS UP (per env: dev, staging, prod — one GCP project each, <prefix>-<env>):
- GCS terraform state bucket  <prefix>-<env>-tfstate  (versioned, noncurrent versions expire after 30d, prevent_destroy)
- Artifact Registry docker repo "app"  ->  <region>-docker.pkg.dev/<prefix>-<env>/app/<name>-api|-web
- Cloud Run v2 services  <app>-api (port 8080)  and  <app>-web (port 3000, Next.js)
- Secret Manager CONTAINERS only: <app>-database-url, <app>-database-direct-url, <app>-session-secret.
  Values are NEVER in terraform — they flow 1Password -> bin/secrets/push-gcp.sh -> Secret Manager.
- Uptime checks + email alerting (modules/ops), enabled per env via alert_email (prod on by default)
- Per-env billing budgets (bootstrap var budget_amount_usd, 0 = off)

SERVICE ACCOUNTS + IAM MODEL:
- <app>-run@<prefix>-<env>     api runtime. run.invoker only; secret access granted PER-SECRET.
- <app>-web@<prefix>-<env>     web runtime. run.invoker only; CANNOT read api secrets.
- <app>-deploy@<prefix>-<env>  CI deployer via GitHub Actions Workload Identity Federation (no SA keys).
  WIF is locked to one repo; the PROD provider additionally requires ref refs/heads/main —
  PR/branch workflows cannot deploy prod by design.

TERRAFORM LAYOUT (copied into every generated project):
- terraform/bootstrap  one apply covering all 3 envs: projects/APIs, state buckets, registry, SAs+WIF,
  secret containers, budgets. Starts on LOCAL state; migrate immediately after first apply with
  \`make bootstrap-migrate-state BUCKET=<prefix>-dev-tfstate\`.
- terraform/modules    project, state-backend, artifact-registry, service-account, secret,
  cloud-run-service, ops
- terraform/envs/<env> the two Cloud Run services + ops, remote state in that env's bucket.
  Secrets are wired by reference: ENV_VAR => { secret, version } (version pinnable, default "latest").

GENERATOR: bin/new-project.sh <app-name> [--prefix|--region|--github-owner|--github-repo|--dest]
Copies scaffold/ + terraform/ + schema/, replaces __TOKENS__, fails closed on leftovers.
App scaffold: pnpm monorepo, apps/api (Express, /readyz health) + apps/web (Next.js),
.github/workflows/ci.yml auth'd via google-github-actions/auth with WIF.

Use tool "new_project" to generate, "infra_runbook" for the exact command sequence,
"secrets_doctor" / "push_secrets" for the secrets workflow.`)
);

// ---------------------------------------------------------------------------
// new_project — run the generator.
// ---------------------------------------------------------------------------
server.registerTool(
  "new_project",
  {
    description:
      "Generate a new project from the gcp-saas-starter scaffold (app code + terraform + CI, all tokens filled). Fails if the destination exists and is non-empty. After this, call infra_runbook for the deploy sequence.",
    inputSchema: {
      app_name: z
        .string()
        .regex(/^[a-z][a-z0-9-]*$/, "kebab-case: [a-z][a-z0-9-]*")
        .describe("App name (kebab-case). Drives service/secret/label names."),
      prefix: z
        .string()
        .optional()
        .describe("GCP project id prefix -> <prefix>-dev|staging|prod. Default: app_name."),
      region: z.string().optional().describe("GCP region. Default: us-central1."),
      github_owner: z
        .string()
        .optional()
        .describe("GitHub owner/org for CI + WIF. Default: app_name."),
      github_repo: z.string().optional().describe("GitHub repo name. Default: app_name."),
      dest: z
        .string()
        .optional()
        .describe("Output directory. Default: ~/Desktop/code/<app_name>."),
    },
  },
  async ({ app_name, prefix, region, github_owner, github_repo, dest }) => {
    const args = [app_name];
    if (prefix) args.push("--prefix", prefix);
    if (region) args.push("--region", region);
    if (github_owner) args.push("--github-owner", github_owner);
    if (github_repo) args.push("--github-repo", github_repo);
    if (dest) args.push("--dest", dest);
    return runScript(resolve(REPO_ROOT, "bin/new-project.sh"), args);
  }
);

// ---------------------------------------------------------------------------
// infra_runbook — concrete, ordered commands to stand up the infra.
// ---------------------------------------------------------------------------
server.registerTool(
  "infra_runbook",
  {
    description:
      "Return the exact ordered command sequence to stand up GCP infra for a generated project: bootstrap apply, state migration, secrets push, first image build, per-env apply, CI/WIF GitHub secrets, smoke test. Pass the project's names to get copy-pasteable commands.",
    inputSchema: {
      app_name: z.string().describe("App name used at generation time."),
      prefix: z.string().optional().describe("Project prefix. Default: app_name."),
      region: z.string().optional().describe("GCP region. Default: us-central1."),
      project_dir: z
        .string()
        .optional()
        .describe("Generated project directory. Default: ~/Desktop/code/<app_name>."),
    },
  },
  async ({ app_name, prefix, region, project_dir }) => {
    const p = prefix || app_name;
    const r = region || "us-central1";
    const dir = project_dir || `~/Desktop/code/${app_name}`;
    return text(`INFRA RUNBOOK for ${app_name} (prefix ${p}, region ${r})
Run from ${dir}. Terraform commands work with tofu or terraform.

1. BOOTSTRAP (one apply covers dev+staging+prod)
   cd ${dir}/terraform/bootstrap
   cp terraform.tfvars.example terraform.tfvars
   # Fill: billing_account; create_projects=true + org_id|folder_id if projects don't exist yet;
   #       budget_amount_usd (e.g. 50) to enable billing alerts.
   tofu init && tofu apply
   tofu output   # note: runtime_sa_emails, web_runtime_sa_emails, deploy_sa_emails, deploy_wif_providers

2. MIGRATE BOOTSTRAP STATE OFF THIS MACHINE (do not skip — local state owns all projects/IAM/WIF)
   cd ${dir}
   make bootstrap-migrate-state BUCKET=${p}-dev-tfstate
   git add terraform/bootstrap/backend_override.tf && git commit -m "chore: bootstrap state -> GCS"

3. SECRET VALUES (1Password -> Secret Manager; containers already exist from step 1)
   # 1Password item "${app_name}-dev" in vault "gcp-saas-starter" needs fields:
   #   database-url, database-direct-url, session-secret
   bin/secrets/doctor.sh --app ${app_name} --env dev --project ${p}-dev
   bin/secrets/push-gcp.sh --app ${app_name} --env dev --project ${p}-dev
   # repeat for staging/prod when ready

4. FIRST IMAGES (env apply needs them to exist)
   gcloud auth configure-docker ${r}-docker.pkg.dev
   docker buildx build --platform linux/amd64 -f apps/api/Dockerfile \\
     -t ${r}-docker.pkg.dev/${p}-dev/app/${app_name}-api:latest --push .
   docker buildx build --platform linux/amd64 -f apps/web/Dockerfile \\
     -t ${r}-docker.pkg.dev/${p}-dev/app/${app_name}-web:latest --push .

5. ENV APPLY (dev first; same pattern for staging/prod)
   cd ${dir}/terraform/envs/dev
   tofu init -backend-config="bucket=${p}-dev-tfstate"
   tofu apply -var-file=dev.tfvars
   # prod.tfvars: min_instances=1 and alert_email are already set; alert_email="" disables ops.

6. CI (GitHub Actions deploys via WIF — no SA keys)
   gh secret set GCP_WORKLOAD_IDENTITY_PROVIDER --body "<deploy_wif_providers[dev] from step 1>"
   gh secret set GCP_DEPLOY_SA --body "${app_name}-deploy@${p}-dev.iam.gserviceaccount.com"
   # NOTE: the prod WIF provider only accepts refs/heads/main — the prod deploy job must run on main.

7. SMOKE TEST
   curl -fsS "$(cd ${dir}/terraform/envs/dev && tofu output -raw api_url 2>/dev/null || gcloud run services describe ${app_name}-api --project ${p}-dev --region ${r} --format='value(status.url)')/readyz"

Secret rotation: push a new version (step 3), then deploy a new Cloud Run revision to pick it up
(version defaults to "latest"; pin via the secrets map in envs/<env>/main.tf for rollback safety).`);
  }
);

// ---------------------------------------------------------------------------
// secrets_doctor — preflight (names only, never values).
// ---------------------------------------------------------------------------
server.registerTool(
  "secrets_doctor",
  {
    description:
      "Preflight the secrets workflow for an app/env: checks op + gcloud tooling, 1Password item/fields, and Secret Manager containers. Prints PASS/MISSING by NAME only — never secret values.",
    inputSchema: {
      app: z.string().describe("App name (kebab)."),
      env: z.enum(["dev", "staging", "prod"]).describe("Target environment."),
      project: z
        .string()
        .optional()
        .describe("GCP project id. Default: active gcloud config project."),
    },
  },
  async ({ app, env, project }) => {
    const args = ["--app", app, "--env", env];
    if (project) args.push("--project", project);
    return runScript(resolve(REPO_ROOT, "bin/secrets/doctor.sh"), args);
  }
);

// ---------------------------------------------------------------------------
// push_secrets — 1Password -> Secret Manager (dry-run by default).
// ---------------------------------------------------------------------------
server.registerTool(
  "push_secrets",
  {
    description:
      "Push secret values from 1Password into the pre-existing Secret Manager containers for an app/env. DRY-RUN BY DEFAULT (prints names + op refs, pushes nothing); set dry_run=false to actually push. Values stream op -> gcloud stdin and are never printed.",
    inputSchema: {
      app: z.string().describe("App name (kebab)."),
      env: z.enum(["dev", "staging", "prod"]).describe("Target environment."),
      project: z.string().describe("GCP project id (e.g. <prefix>-dev)."),
      only: z
        .string()
        .optional()
        .describe("Comma-separated subset of keys (e.g. database-url,session-secret)."),
      dry_run: z.boolean().optional().describe("Default true. Set false to push for real."),
    },
  },
  async ({ app, env, project, only, dry_run }) => {
    const args = ["--app", app, "--env", env, "--project", project];
    if (only) args.push("--only", only);
    if (dry_run !== false) args.push("--dry-run");
    return runScript(resolve(REPO_ROOT, "bin/secrets/push-gcp.sh"), args);
  }
);

await server.connect(new StdioServerTransport());

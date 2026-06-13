# Agent report — secrets-workflow

## Files changed (all owned paths)
- `bin/secrets/doctor.sh` (new, executable)
- `bin/secrets/push-gcp.sh` (new, executable)
- `scaffold/.env.example` (new)
- `scaffold/.env.deploy.example` (new)

## What they do
- **doctor.sh** — preflight checklist. Verifies `op` installed + signed in (`op whoami`),
  `gcloud` installed + project resolvable (flag/env or active config), and that the
  1Password vault + item exist. Prints PASS/MISSING by NAME only, never a value. Exits
  non-zero if any required check is MISSING. Inputs via `--app/--env/--project/--op-vault/--op-item`
  or `$APP/$ENV/$GCP_PROJECT/$OP_VAULT/$OP_ITEM`. `--help` supported.
- **push-gcp.sh** — pushes secret VALUES from 1Password into NEW Secret Manager versions.
  Value path is strictly `op read --no-newline <ref> | gcloud secrets versions add <app>-<key> --data-file=-`.
  Value never lands in a shell variable, temp file, command args, trace, or terminal.
  Containers are assumed to exist (terraform-owned); a missing container is reported by
  NAME with `[SKIP] ... run terraform first` and never created here. Confirms by NAME only.
  Default key set: `database-url`, `database-direct-url`. Optional (via `--only`):
  `stripe-secret-key`, `stripe-webhook-secret`, `google-client-id`, `google-client-secret`.
  `--dry-run` prints planned names + op refs without touching op/gcloud. Idempotent-friendly
  (adding a version is naturally repeatable).
- **scaffold/.env.example** — local dev template: `DATABASE_URL`, `DATABASE_DIRECT_URL`,
  `PORT=8080`, `NEXT_PUBLIC_API_URL`, plus commented SLOTS (keys + 1-line comments, no values)
  for Stripe / Twilio / Resend / Google OAuth / Gemini-via-Vertex (noted: use Vertex endpoint,
  ADC auth, no consumer API key). States that prod values come from 1Password, not this file.
- **scaffold/.env.deploy.example** — non-secret deploy config: `GCP_PROJECT_PREFIX=__PROJECT_PREFIX__`,
  `GCP_REGION=__REGION__`, `APP=__APP_NAME__`, the op vault/item reference convention, and the list
  of `<app>-<key>` Secret Manager NAMES managed by push-gcp.sh. No secret values.

## Commands run / tests passed
- `bash -n bin/secrets/doctor.sh` → OK
- `bash -n bin/secrets/push-gcp.sh` → OK
- `grep 'set -x'` → only a comment match (no actual `set -x`); both scripts have `set -euo pipefail`
- `doctor.sh --help` / `push-gcp.sh --help` → render usage, exit 0
- `push-gcp.sh ... --dry-run` (default + `--only` mix) → correct PLAN output, rc=0
- `push-gcp.sh --only bogus-key` → rejected, rc=1; `--env qa` → rejected, rc=1
- `doctor.sh --app demo-app --env dev --project demo-app-dev` → checklist renders, MISSING for
  op-signin (op not authenticated in this sandbox), exits rc=1 (fail closed)
- Verified flags exist: `op read -n/--no-newline` (stdout), `gcloud secrets versions add --data-file=-` (stdin)
- shellcheck NOT available on this machine — used `bash -n` instead.

## Assumptions
- 1Password convention: vault `gcp-saas-starter` (overridable), item `<app>-<env>` (e.g. `demo-app-dev`),
  field name == secret key (e.g. field `database-url`). op ref = `op://<vault>/<item>/<field>`.
  Documented in `.env.deploy.example`; overridable via flags/env.
- Default-pushed secrets are the two DB URLs (the runtime secrets every app needs). Integration
  secrets are opt-in via `--only` since not every generated app wires every provider. This matches
  the "no provisioning, just slots" contract.
- Tokens `__APP_NAME__/__PROJECT_PREFIX__/__REGION__` used verbatim in `.env.deploy.example` per
  decisions.md; `bin/new-project.sh` (repo-scaffold) substitutes them.

## Open integration requests
- None. Stayed entirely within owned paths.

## Risks / blockers
- Could not run doctor.sh to a full PASS or exercise a real push here: no active `op` session and
  no real SM containers in this sandbox. Logic was exercised via `--dry-run`, validation paths, and
  `op`/`gcloud` flag verification. A live smoke test requires `eval $(op signin)` + terraform-created
  containers (Wave 2/3).
- Secret key set is deliberately minimal (DB + opt-in integrations). If downstream Cloud Run wiring
  (terraform-runtime / scaffold-integration) expects additional always-on secret containers, the
  `SECRET_KEYS` array and the `.env.deploy.example` NAME list must stay in sync — flag for coordinator
  if the runtime `--set-secrets` map diverges.

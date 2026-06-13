# Agent report — repo-scaffold (Wave 1)

## Files changed (all within owned paths)
- `scaffold/.tokens.json` — `{ "requiredTokens": [__APP_NAME__, __PROJECT_PREFIX__, __REGION__, __GITHUB_OWNER__, __GITHUB_REPO__] }`
- `bin/new-project.sh` — strict-bash generator (chmod +x)
- `Makefile` — root template Makefile (help default, new, fmt, validate, guarded destroy)
- `package.json` — minimal, name=gcp-saas-starter, private, no runtime deps, `tokens:check` script
- `pnpm-workspace.yaml` — minimal (`packages: []`; template itself is not a workspace)
- `.gitignore` — node_modules/dist/.next/.terraform/tfstate/.env; keeps `.terraform.lock.hcl` and `*.example`

## Behavior implemented
- `new-project.sh <app-name> [--prefix P] [--region R] [--github-owner O] [--github-repo Rname] [--dest DIR]`
- `set -euo pipefail`, no `set -x`. Fails closed on missing/invalid app-name (kebab-only).
- Defaults: prefix=app-name, region=us-central1, github-owner=app-name, github-repo=app-name,
  dest=`~/Desktop/code/<app-name>`.
- Copies `scaffold/` via `find`, pruning `node_modules`, `.terraform`, `dist` (also skips `.git`).
- Token replacement uses macOS bsd `sed -i ''` with value escaping for sed-special chars.
- After replacement, greps the dest tree for `/__[A-Z_]+__/`; if any remain, prints offenders and
  exits non-zero (exit 2). Prints a next-steps runbook on success.
- Refuses if dest exists and is non-empty.

## Commands run / tests passed
- `bash -n bin/new-project.sh` → syntax OK
- TEST 1: generate against the REAL (currently token-free) scaffold → exit 0; `.ops/portfolio.json`
  and `.tokens.json` copied.
- TEST 2: isolated fake scaffold with all 5 tokens → fully resolved (`demo-app`/`dp`/`europe-west1`/`acme/widget`).
- TEST 3: injected unknown token `__NOT_A_REAL_TOKEN__` → guard FAILED with exit 2 listing the offending
  file:line (proves leftover-token guard works as required by decisions.md §Generation tokens).
- Exclusion check: `node_modules/` and `dist/` under scaffold were NOT copied.
- Fail-closed: no app-name → exit 1 + usage; `Bad_Name` → exit 1 (kebab validation).
- `make` (default → help) OK; `make validate` OK; `make new` OK; `make fmt` runs `tofu fmt -recursive` OK.
- `make destroy` → exit non-zero (refuses); `make destroy DESTROY_OK=true` → also exit non-zero
  (no destroy actions defined in template). No default destroy target.
- `pnpm`-style `tokens:check` node one-liner → "tokens OK".

## Assumptions
- This machine has bsd `sed` (confirmed) → used `sed -i ''`. Not portable to GNU sed, but decisions.md /
  task spec explicitly target macOS.
- `terraform` absent, `tofu` present → `make fmt` falls back to tofu (matches decisions.md toolchain note).
- The template repo is intentionally NOT a pnpm workspace; only generated projects are. `pnpm-workspace.yaml`
  at scaffold root is owned by scaffold-integration (separate file), so I left mine minimal/empty here.
- Region default kept literal `us-central1` per shared constants.

## Open integration requests
- None. All deliverables are within owned paths.

## Risks / blockers
- Full end-to-end generator proof (every scaffold file resolving with zero leftover tokens) is a Wave 3
  task — other agents have not yet populated `scaffold/apps`, `terraform`, `.env.example`, etc. When those
  files land with `__TOKEN__` placeholders, the guard will correctly enforce complete replacement. Verified
  the guard FAILS as designed when tokens remain (per task instruction).
- If any future scaffold file is binary, the blanket `sed`/`grep -REn` pass could misbehave; current scaffold
  is all text. Flagging for Wave 3 if binaries are introduced.

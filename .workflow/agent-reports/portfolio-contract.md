# Agent report: portfolio-contract

## Files changed (only owned paths)
- `scaffold/.ops/portfolio.json` — tokenized example portfolio file
- `schema/validate-portfolio.mjs` — dependency-free draft-07 (subset) validator

## What was built
### scaffold/.ops/portfolio.json
Tokenized (`__APP_NAME__`, `__PROJECT_PREFIX__`, `__REGION__`, `__GITHUB_OWNER__`, `__GITHUB_REPO__`).
- schemaVersion 1, app/displayName `__APP_NAME__`, repo `github.com/__GITHUB_OWNER__/__GITHUB_REPO__`, managedBy `gcp-saas-starter`.
- environments dev/staging/prod, each: projectId `__PROJECT_PREFIX__-<env>`, region `__REGION__`,
  budgetMonthlyUsd dev 25 / staging 50 / prod 150,
  services `api`+`web` both `{type:cloud-run, name:__APP_NAME__-(api|web)}`,
  database `{provider:neon, branch: dev|staging|main}` (prod → main).

### schema/validate-portfolio.mjs
Pure Node ESM, zero npm deps. Reads `schema/portfolio.schema.json` (relative to the script) and a
target from `argv[2]` (default `./.ops/portfolio.json`). Implements the draft-07 keywords this schema
uses: `type` (incl. integer/number), `required`, `additionalProperties:false`,
`additionalProperties:<schema>`, `const`, `enum`, `pattern` (RegExp), `minLength`, `minItems`,
`minProperties`, `minimum`, and local `$ref`/`$defs` resolution (JSON-pointer) for
environment/service/database. Clear `PASS`/`FAIL` output with offending JSON path; exit 0 pass / 1 fail.

## Commands run / tests passed
- Raw tokenized `scaffold/.ops/portfolio.json` → **FAIL** (10 errors, all pattern mismatches on
  lowercase patterns for app/projectId/service names) — exit 1. Correct/expected.
- De-tokenized copy (app=demo-app, prefix=demo-app, owner=billy, repo=demo-app, region=us-central1)
  → **PASS** — exit 0.
- Extra negative-case fixtures confirm const/enum/minLength/minimum/additionalProperties/minItems all
  fire correctly (10 distinct errors caught; empty environments → minItems error).

## Assumptions
- Schema treats `budgetMonthlyUsd` and `database` as optional; included them anyway per deliverable spec.
- `region` has no pattern in the schema, so `__REGION__` does not by itself cause a tokenized failure —
  the lowercase patterns on app/projectId/service-name are what force the tokenized file to fail (as intended).
- Validator resolves only local `#/...` refs (the schema uses no remote refs).

## Open integration requests
- None. `make portfolio-register` (Makefile, owned by repo-scaffold/scaffold-integration) should call
  `node schema/validate-portfolio.mjs scaffold/.ops/portfolio.json` on the generated (de-tokenized) app
  before upload to `gs://founder-ops-registry/<app>.json`. Flagging for those owners; no file edit needed from me.

## Risks / blockers
- None. Files are self-contained; `schema/portfolio.schema.json` left untouched (FROZEN/read-only).

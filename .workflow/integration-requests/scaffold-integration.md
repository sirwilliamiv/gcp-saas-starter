# Integration request — scaffold-integration → repo-scaffold (+ coordinator)

## Context
My deliverables (`scaffold/package.json`, `scaffold/Makefile`, root `validate` script)
invoke the portfolio validator at the path `schema/validate-portfolio.mjs` and it
reads `schema/portfolio.schema.json` (sibling), exactly as the frozen Portfolio
contract specifies:

- `scaffold/Makefile` target `portfolio-register`:
  `node schema/validate-portfolio.mjs .ops/portfolio.json && gcloud storage cp .ops/portfolio.json gs://founder-ops-registry/__APP_NAME__.json`
- `scaffold/package.json` scripts `validate:portfolio` and `portfolio-register`
  call `node schema/validate-portfolio.mjs .ops/portfolio.json`.

These commands run from the GENERATED project root and expect a `schema/`
directory containing both `validate-portfolio.mjs` and `portfolio.schema.json`.

## Problem
`schema/` lives OUTSIDE `scaffold/` in the template repo (owned by
portfolio-contract / coordinator). The generator `bin/new-project.sh` (owned by
repo-scaffold) currently appears to copy only `scaffold/**` into the new project.
If `schema/` is not also copied into the generated project root, then
`make validate`, `make portfolio-register`, and `pnpm run validate` in the
generated app will fail with `cannot read schema at .../schema/portfolio.schema.json`.

I did NOT copy `schema/` into `scaffold/` myself because those paths are not in
my ownership (hard rule: only edit owned paths).

## Requested action (repo-scaffold)
In `bin/new-project.sh`, ensure the generated project root receives a `schema/`
directory containing **both** files, copied verbatim from the template repo:

    cp -R schema/ "$DEST/schema/"
    # must include: validate-portfolio.mjs, portfolio.schema.json

(Equivalently: copy `schema/validate-portfolio.mjs` and
`schema/portfolio.schema.json` into `$DEST/schema/`.)

Do NOT token-substitute these files — they are dependency-free and app-agnostic.
The generator's "no `__...__` token remains" check must still pass; neither file
contains generation tokens, so they are safe.

## Also relevant (coordinator)
The frozen Portfolio contract already mandates `node schema/validate-portfolio.mjs`
from the generated app; this request only asks that generation physically includes
the `schema/` dir so that contract is satisfiable in the generated tree.

## Impact if not applied
`make validate` / `make portfolio-register` in every generated project fail at
the portfolio-validation step (missing `schema/`), blocking Wave 3 registry upload.

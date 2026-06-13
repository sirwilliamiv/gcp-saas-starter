# Agent report: app-api

## Scope
Phase 1 only. Built a minimal-but-real Express+TS (ESM) API service and the shared package.

## Files changed (all under owned paths)
- `scaffold/packages/shared/package.json` — `@__APP_NAME__/shared`, ESM, tsc build, declarations.
- `scaffold/packages/shared/tsconfig.json` — NodeNext/ES2022/strict, emits dist + .d.ts.
- `scaffold/packages/shared/src/index.ts` — structured JSON logger (info/warn/error), `getEnv`/`requireEnv` (`.trim()`ed), `fireAndForgetPrismaWarmup(prisma)` (non-blocking, documented, dependency-free `PrismaLike` shape).
- `scaffold/apps/api/package.json` — `@__APP_NAME__/api`, ESM, scripts build/dev(tsx watch)/start(node dist), deps express + `@__APP_NAME__/shared` (workspace:*), devDeps typescript/tsx/@types/express/@types/node. pnpm workspace compatible.
- `scaffold/apps/api/tsconfig.json` — NodeNext/ES2022/strict, outDir dist.
- `scaffold/apps/api/src/env.ts` — trims all env, PORT default 8080, DATABASE_URL/DATABASE_DIRECT_URL read but optional at boot; typed `ApiConfig`.
- `scaffold/apps/api/src/index.ts` — `trust proxy=1`, `etag=false`, global `Cache-Control: no-store`, explicit CORS allowedMethods `GET,POST,PUT,PATCH,DELETE,OPTIONS` (OPTIONS → 204), `GET /readyz` → 200 `{status:'ok'}`, listens on `process.env.PORT||8080` host `0.0.0.0`, SIGTERM/SIGINT graceful shutdown. Relative imports use `.js`.
- `scaffold/apps/api/Dockerfile` — multi-stage `node:20-alpine`, openssl, corepack `pnpm@10`, workspace-aware (copies root manifests + apps/api + packages/shared manifests, then sources), builds shared then api, `pnpm deploy --prod` prune, non-root `nodejs` user, runtime runs `node dist/index.js`, `EXPOSE 8080`, `PORT` default 8080.
- `scaffold/apps/api/.dockerignore`.

## Commands run / tests passed
- `tsc --noEmit` on shared → clean (verified with TS 5.6.3 + @types/node).
- Built shared to dist, then typechecked api against the real built `@__APP_NAME__/shared` + express types → clean.
- `tsc` build of api emits `dist/{env,index}.js`.
- Ran the built server: `GET /readyz` → `HTTP 200 {"status":"ok"}` with `Cache-Control: no-store`, `Access-Control-Allow-Methods: GET,POST,PUT,PATCH,DELETE,OPTIONS`, NO ETag header (etag disabled). `OPTIONS /readyz` → `HTTP 204` with the same CORS headers. Logger emits structured JSON. Graceful shutdown fires on SIGTERM.
- All transient dist/node_modules symlinks used for verification were removed; final owned tree contains only source files.

## Assumptions
- Used `__APP_NAME__` token verbatim in package names and the import specifier `@__APP_NAME__/shared` per decisions.md "keep the token". Generator (`bin/new-project.sh`) replaces it; offline typecheck was done by aliasing the built shared package to the tokenized scoped name.
- Express version `^4.21.1` (stable v4) and `@types/express@^4.17.21` to match.
- Minimal hand-rolled CORS middleware (no `cors` dep) to keep deps lean; honors `CORS_ORIGINS` env allowlist, defaults to `*`.
- `fireAndForgetPrismaWarmup` takes a passed-in PrismaClient (apps/db owns the actual client) and depends only on a structural `PrismaLike` so shared stays dependency-free.

## Open integration requests
- None. (No edits outside owned paths.)

## Risks / blockers / integration dependencies
- **Docker build not run.** The api Dockerfile is workspace-aware and COPYs root `package.json`, `pnpm-lock.yaml`, `pnpm-workspace.yaml` — these are owned by repo-scaffold / scaffold-integration and do not exist yet (Wave 2). `docker build` must be run from the **repo/scaffold root** as build context once those root manifests + lockfile exist. Verified the service builds and runs locally via tsc instead.
- The Dockerfile assumes the root has a `pnpm-workspace.yaml` listing `apps/*` and `packages/*` and a committed `pnpm-lock.yaml` (for `--frozen-lockfile`). If scaffold-integration places the lockfile elsewhere or omits it, the `--frozen-lockfile` flag will need adjustment — flag for Wave 2 coordination.
- `pnpm deploy --prod --legacy` is used to produce the pruned runtime tree; requires pnpm@10 (pinned). If the workspace uses a non-default `pnpm` store layout this is unaffected.

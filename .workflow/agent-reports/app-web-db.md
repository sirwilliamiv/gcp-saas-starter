# Agent report: app-web-db

## Scope
Phase 1 scaffold for `scaffold/apps/web` (Next.js 15 standalone) and `scaffold/apps/db` (Prisma). Owned paths only.

## Files created
### scaffold/apps/web
- `package.json` — name `@__APP_NAME__/web`, scripts dev/build/start, deps next/react/react-dom (+ TS types as dev deps).
- `next.config.mjs` — `output: 'standalone'`, exposes `NEXT_PUBLIC_API_URL`, pins `outputFileTracingRoot` to monorepo root for deterministic standalone layout.
- `app/layout.tsx`, `app/page.tsx` — App Router; page reads `process.env.NEXT_PUBLIC_API_URL`.
- `Dockerfile` — multi-stage `node:20-alpine` (deps/builder/runner); `ARG NEXT_PUBLIC_API_URL` threaded to `ENV` before `next build`; corepack pnpm@10; non-root `nextjs` user; copies `.next/standalone` + `.next/static` + `public`; `PORT=3000`, `HOSTNAME=0.0.0.0`, `NEXT_TELEMETRY_DISABLED=1`; `CMD ["node","apps/web/server.js"]`.
- `.dockerignore`, `tsconfig.json`, `next-env.d.ts`, `public/.gitkeep` (keeps Dockerfile `public` COPY valid).

### scaffold/apps/db
- `package.json` — name `@__APP_NAME__/db`, scripts `db:migrate:deploy` (prisma migrate deploy) + `db:generate`, deps prisma + @prisma/client (v6).
- `prisma/schema.prisma` — postgresql datasource with `url = env(DATABASE_URL)` + `directUrl = env(DATABASE_DIRECT_URL)`; `prisma-client-js` generator; `HealthCheck { id String @id @default(cuid()) createdAt DateTime @default(now()) }`.
- `prisma/migrations/0_init/migration.sql` — creates `HealthCheck` table (so `migrate deploy` works).
- `prisma/migrations/migration_lock.toml` — `provider = "postgresql"`.

## Commands run / tests passed
- `prisma validate` → "schema is valid".
- `prisma format` → formatted clean.
- Real `next build` in a temporary detokenized copy → compiled successfully, standalone output produced.
- Reproduced the monorepo workspace layout and rebuilt → confirmed standalone nests deterministically as `.next/standalone/apps/web/server.js` (matches Dockerfile CMD + static COPY path) thanks to pinned `outputFileTracingRoot`.
- Booted the assembled standalone runner (`PORT=3000 HOSTNAME=0.0.0.0 node apps/web/server.js`) → HTTP 200, baked `NEXT_PUBLIC_API_URL` rendered in page body.
- Cleaned all build artifacts; restored tokenized `package.json` (`@__APP_NAME__/web`). No node_modules/.next/lockfiles left in owned paths.

## Assumptions
- Docker/CI build context is the monorepo root (Dockerfile copies `pnpm-workspace.yaml`, root `package.json`, `apps/web`). The optional `pnpm-lock.yaml*` COPY tolerates absence; falls back to non-frozen install.
- Prisma 6.x is the target major (current GA). Pooled/direct URL env names per decisions.md (`DATABASE_URL`, `DATABASE_DIRECT_URL`).
- `__APP_NAME__` tokens left intact only in package names + page copy, replaced by the generator.

## Open integration requests
None. Did not touch root `pnpm-workspace.yaml`, root `package.json`, Dockerfiles for api, cloudbuild, or `.env.example` — all owned by other agents.

## Risks / blockers
- The standalone `server.js` path depends on `outputFileTracingRoot` resolving to the monorepo root at build time. Pinned explicitly in `next.config.mjs`, verified by rebuild. If scaffold-integration changes the Docker build context depth, the `CMD`/static COPY path must be revisited.
- Prisma client generation/warmup wiring lives in `packages/shared` (app-api owner); db package only provides schema + migrate scripts per ownership split.

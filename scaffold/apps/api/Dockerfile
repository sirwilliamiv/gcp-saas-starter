# syntax=docker/dockerfile:1

###############################################################################
# Builder
###############################################################################
FROM node:20-alpine AS builder

# openssl is required by Prisma engines (the shared workspace may pull it in).
RUN apk add --no-cache openssl

# Pin pnpm to a major that supports the Node 20 base (pnpm@latest can exceed it).
RUN corepack enable && corepack prepare pnpm@10.7.1 --activate

WORKDIR /app

# Workspace-aware install: copy root manifests + every workspace package manifest
# first so the dependency layer is cached independently of source changes.
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
COPY apps/api/package.json apps/api/package.json
COPY packages/shared/package.json packages/shared/package.json

RUN pnpm install --frozen-lockfile

# Now copy sources and build shared first, then the api.
COPY packages/shared packages/shared
COPY apps/api apps/api

RUN pnpm --filter "@__APP_NAME__/shared" run build \
 && pnpm --filter "@__APP_NAME__/api" run build

# Produce a pruned, production-only deployable tree for apps/api.
RUN pnpm --filter "@__APP_NAME__/api" deploy --prod --legacy /app/deploy

###############################################################################
# Runtime
###############################################################################
FROM node:20-alpine AS runtime

RUN apk add --no-cache openssl

ENV NODE_ENV=production
ENV PORT=8080

WORKDIR /app

# Non-root user.
RUN addgroup -S nodejs && adduser -S nodejs -G nodejs

COPY --from=builder --chown=nodejs:nodejs /app/deploy ./

USER nodejs

EXPOSE 8080

CMD ["node", "dist/index.js"]

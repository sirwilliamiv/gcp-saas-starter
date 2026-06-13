/**
 * @__APP_NAME__/shared
 *
 * Tiny shared layer for the API (and other services):
 *  - structured JSON logger (info/warn/error)
 *  - env getter that .trim()s values (Secret Manager values can carry a trailing newline)
 *  - fireAndForget Prisma warmup helper (non-blocking)
 */

export type LogLevel = "info" | "warn" | "error";

export interface LogFields {
  [key: string]: unknown;
}

function emit(level: LogLevel, message: string, fields?: LogFields): void {
  const record = {
    level,
    message,
    time: new Date().toISOString(),
    ...(fields ?? {}),
  };
  const line = JSON.stringify(record);
  if (level === "error") {
    console.error(line);
  } else if (level === "warn") {
    console.warn(line);
  } else {
    console.log(line);
  }
}

export const logger = {
  info(message: string, fields?: LogFields): void {
    emit("info", message, fields);
  },
  warn(message: string, fields?: LogFields): void {
    emit("warn", message, fields);
  },
  error(message: string, fields?: LogFields): void {
    emit("error", message, fields);
  },
};

/**
 * Read an environment variable and `.trim()` it.
 *
 * Secret Manager values (and many CI-injected vars) can carry a trailing newline,
 * which breaks header comparisons and connection strings. Always trim.
 *
 * @param name      env var name
 * @param fallback  optional default when the var is unset/empty after trim
 */
export function getEnv(name: string, fallback?: string): string | undefined {
  const raw = process.env[name];
  if (raw === undefined) return fallback;
  const trimmed = raw.trim();
  return trimmed.length === 0 ? fallback : trimmed;
}

/**
 * Like {@link getEnv} but throws when the value is missing/empty.
 */
export function requireEnv(name: string): string {
  const value = getEnv(name);
  if (value === undefined) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

/**
 * Minimal structural shape of a Prisma client that we depend on for warmup.
 * We avoid importing @prisma/client here so this package stays dependency-free.
 */
export interface PrismaLike {
  $queryRaw: (query: TemplateStringsArray, ...values: unknown[]) => Promise<unknown>;
}

/**
 * Fire-and-forget Prisma connection warmup.
 *
 * Cold Prisma clients pay a connection cost on the first query. Calling this at
 * boot warms the pool WITHOUT blocking startup or the readiness probe: it returns
 * immediately (void) and swallows/logs any error so a transient DB hiccup never
 * crashes the process or delays `/readyz`.
 *
 * Intentionally non-blocking — do NOT await it. The real PrismaClient is owned by
 * apps/db; the API passes its instance in.
 *
 * @param prisma a PrismaClient (or compatible) instance
 */
export function fireAndForgetPrismaWarmup(prisma: PrismaLike): void {
  void Promise.resolve()
    .then(() => prisma.$queryRaw`SELECT 1`)
    .then(() => {
      logger.info("prisma warmup ok");
    })
    .catch((err: unknown) => {
      logger.warn("prisma warmup failed (non-fatal)", {
        error: err instanceof Error ? err.message : String(err),
      });
    });
}

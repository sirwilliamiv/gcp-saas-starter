/**
 * Typed env config for the API.
 *
 * All values are `.trim()`ed because Secret Manager (and some CI injectors) can
 * append a trailing newline that would corrupt connection strings / comparisons.
 * Secret-backed values (DATABASE_URL, etc.) are read but OPTIONAL at boot so the
 * container can start and serve `/readyz` even before secrets are wired.
 */

function readTrimmed(name: string): string | undefined {
  const raw = process.env[name];
  if (raw === undefined) return undefined;
  const trimmed = raw.trim();
  return trimmed.length === 0 ? undefined : trimmed;
}

function readNumber(name: string, fallback: number): number {
  const raw = readTrimmed(name);
  if (raw === undefined) return fallback;
  const n = Number(raw);
  return Number.isFinite(n) ? n : fallback;
}

export interface ApiConfig {
  /** Port to listen on. Cloud Run injects PORT; default 8080. */
  port: number;
  /** Deployment environment label (dev|staging|prod), best-effort. */
  nodeEnv: string;
  /** Comma-separated allowlist of CORS origins ("*" if unset). */
  corsOrigins: string[];
  /** Pooled connection string (optional at boot). */
  databaseUrl?: string;
  /** Direct connection string for migrations (optional at boot). */
  databaseDirectUrl?: string;
}

export const config: ApiConfig = {
  port: readNumber("PORT", 8080),
  nodeEnv: readTrimmed("NODE_ENV") ?? "development",
  corsOrigins: (() => {
    const raw = readTrimmed("CORS_ORIGINS");
    if (raw === undefined) return ["*"];
    return raw
      .split(",")
      .map((o) => o.trim())
      .filter((o) => o.length > 0);
  })(),
  databaseUrl: readTrimmed("DATABASE_URL"),
  databaseDirectUrl: readTrimmed("DATABASE_DIRECT_URL"),
};

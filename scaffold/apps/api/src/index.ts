import express, { type Request, type Response, type NextFunction } from "express";
import { logger } from "@__APP_NAME__/shared";
import { config } from "./env.js";

const ALLOWED_METHODS = "GET,POST,PUT,PATCH,DELETE,OPTIONS";

const app = express();

// Cloud Run's front-end is exactly one hop — trust exactly one proxy, never `true`
// (which would let clients forge X-Forwarded-For).
app.set("trust proxy", 1);

// Disable Express's default ETag layer: dynamic user-scoped JSON must never return
// 304 Not Modified (CORS fetches with Authorization don't use the browser cache,
// so a 304 arrives as an empty body).
app.set("etag", false);

app.use(express.json());

// Global: never cache user-scoped API responses anywhere.
app.use((_req: Request, res: Response, next: NextFunction) => {
  res.setHeader("Cache-Control", "no-store");
  next();
});

// Minimal explicit CORS (no extra dependency). Explicit allowedMethods so adding a
// new HTTP method is a deliberate edit here.
app.use((req: Request, res: Response, next: NextFunction) => {
  const origin = req.headers.origin;
  const allowAll = config.corsOrigins.includes("*");
  if (allowAll) {
    res.setHeader("Access-Control-Allow-Origin", "*");
  } else if (origin && config.corsOrigins.includes(origin)) {
    res.setHeader("Access-Control-Allow-Origin", origin);
    res.setHeader("Vary", "Origin");
  }
  res.setHeader("Access-Control-Allow-Methods", ALLOWED_METHODS);
  res.setHeader(
    "Access-Control-Allow-Headers",
    req.headers["access-control-request-headers"] ?? "Content-Type,Authorization",
  );
  res.setHeader("Access-Control-Max-Age", "86400");
  if (req.method === "OPTIONS") {
    res.status(204).end();
    return;
  }
  next();
});

// Health/readiness — NEVER /healthz (Cloud Run GFE intercepts that path).
app.get("/readyz", (_req: Request, res: Response) => {
  res.status(200).json({ status: "ok" });
});

const server = app.listen(config.port, "0.0.0.0", () => {
  logger.info("api listening", { port: config.port, env: config.nodeEnv });
});

function shutdown(signal: string): void {
  logger.info("shutting down", { signal });
  server.close(() => process.exit(0));
}

process.on("SIGTERM", () => shutdown("SIGTERM"));
process.on("SIGINT", () => shutdown("SIGINT"));

export { app };

import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));

/** @type {import('next').NextConfig} */
const nextConfig = {
  output: 'standalone',
  reactStrictMode: true,
  // Pin the file-tracing root to the monorepo root so the standalone output
  // always nests deterministically as `apps/web/server.js` regardless of how
  // Next infers the workspace root. The Docker build context is the monorepo
  // root mounted at /app, matching this layout.
  outputFileTracingRoot: resolve(__dirname, '../..'),
  env: {
    NEXT_PUBLIC_API_URL: process.env.NEXT_PUBLIC_API_URL,
  },
};

export default nextConfig;

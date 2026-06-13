#!/usr/bin/env bash
#
# deploy.sh — build & deploy __APP_NAME__ (api + web) to Cloud Run for one env.
#
# Usage: ./deploy.sh <dev|staging|prod>
#
# Pipeline:
#   1. Read non-secret deploy config from .env.deploy.
#   2. Build api & web images via Cloud Build (Artifact Registry).
#   3. Run `prisma migrate deploy` against DATABASE_DIRECT_URL (pulled from
#      Secret Manager at deploy time) BEFORE any new revision serves traffic.
#   4. Deploy api & web to Cloud Run with runtime secrets wired via --set-secrets.
#   5. Poll /readyz on each service until healthy.
#
# Secret VALUES are never printed, echoed, or written to disk. The direct DB URL
# is held only in a local shell variable for the migrate step.

set -euo pipefail

# --- args -------------------------------------------------------------------
ENV="${1:-}"
case "${ENV}" in
  dev|staging|prod) ;;
  *)
    echo "usage: $0 <dev|staging|prod>" >&2
    exit 2
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

# --- config -----------------------------------------------------------------
ENV_FILE=".env.deploy"
if [[ ! -f "${ENV_FILE}" ]]; then
  echo "error: ${ENV_FILE} not found. Copy .env.deploy.example to .env.deploy." >&2
  exit 1
fi
# shellcheck disable=SC1090
set -a
source "${ENV_FILE}"
set +a

APP="${APP:-__APP_NAME__}"
REGION="${GCP_REGION:-__REGION__}"
PROJECT_PREFIX="${GCP_PROJECT_PREFIX:-__PROJECT_PREFIX__}"
PROJECT_ID="${PROJECT_PREFIX}-${ENV}"

API_SERVICE="${APP}-api"
WEB_SERVICE="${APP}-web"
REGISTRY_HOST="${REGION}-docker.pkg.dev"
API_IMAGE="${REGISTRY_HOST}/${PROJECT_ID}/app/${API_SERVICE}:latest"
WEB_IMAGE="${REGISTRY_HOST}/${PROJECT_ID}/app/${WEB_SERVICE}:latest"

# Secret Manager container names (contract: <app>-<key>).
DB_URL_SECRET="${APP}-database-url"
DB_DIRECT_URL_SECRET="${APP}-database-direct-url"

# Scaling per env: prod min=1, others min=0. max default 4.
if [[ "${ENV}" == "prod" ]]; then
  MIN_INSTANCES=1
else
  MIN_INSTANCES=0
fi
MAX_INSTANCES="${MAX_INSTANCES:-4}"

# gcloud reads the operator's active config project unless told otherwise.
export CLOUDSDK_CORE_PROJECT="${PROJECT_ID}"

echo ">> deploying ${APP} to env=${ENV} project=${PROJECT_ID} region=${REGION}"

# --- 1. build images via Cloud Build ---------------------------------------
echo ">> building api image via Cloud Build"
gcloud builds submit \
  --project "${PROJECT_ID}" \
  --config cloudbuild.api.yaml \
  --substitutions "_REGION=${REGION}" \
  .

echo ">> building web image via Cloud Build"
# Resolve the api URL to bake into the web bundle, if the api is already deployed.
API_URL="$(gcloud run services describe "${API_SERVICE}" \
  --project "${PROJECT_ID}" --region "${REGION}" \
  --format 'value(status.url)' 2>/dev/null || true)"
gcloud builds submit \
  --project "${PROJECT_ID}" \
  --config cloudbuild.web.yaml \
  --substitutions "_REGION=${REGION},_NEXT_PUBLIC_API_URL=${API_URL}" \
  .

# --- 2. run prisma migrate deploy BEFORE serving ----------------------------
echo ">> running database migrations (prisma migrate deploy)"
# Pull the DIRECT url from Secret Manager into a local variable only.
DATABASE_DIRECT_URL="$(gcloud secrets versions access latest \
  --project "${PROJECT_ID}" \
  --secret "${DB_DIRECT_URL_SECRET}")"
DATABASE_DIRECT_URL="${DATABASE_DIRECT_URL%$'\n'}"
export DATABASE_DIRECT_URL
export DATABASE_URL="${DATABASE_DIRECT_URL}"
pnpm --filter "@${APP}/db" run db:migrate:deploy
unset DATABASE_DIRECT_URL DATABASE_URL

# --- 3. deploy api ----------------------------------------------------------
echo ">> deploying ${API_SERVICE} to Cloud Run"
gcloud run deploy "${API_SERVICE}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --image "${API_IMAGE}" \
  --port 8080 \
  --min-instances "${MIN_INSTANCES}" \
  --max-instances "${MAX_INSTANCES}" \
  --allow-unauthenticated \
  --set-env-vars "NODE_ENV=production" \
  --set-secrets "DATABASE_URL=${DB_URL_SECRET}:latest,DATABASE_DIRECT_URL=${DB_DIRECT_URL_SECRET}:latest"

API_URL="$(gcloud run services describe "${API_SERVICE}" \
  --project "${PROJECT_ID}" --region "${REGION}" \
  --format 'value(status.url)')"

# --- 4. deploy web ----------------------------------------------------------
echo ">> deploying ${WEB_SERVICE} to Cloud Run"
gcloud run deploy "${WEB_SERVICE}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --image "${WEB_IMAGE}" \
  --port 3000 \
  --min-instances "${MIN_INSTANCES}" \
  --max-instances "${MAX_INSTANCES}" \
  --allow-unauthenticated \
  --set-env-vars "NODE_ENV=production,NEXT_PUBLIC_API_URL=${API_URL}"

WEB_URL="$(gcloud run services describe "${WEB_SERVICE}" \
  --project "${PROJECT_ID}" --region "${REGION}" \
  --format 'value(status.url)')"

# --- 5. health checks on /readyz -------------------------------------------
readyz_check() {
  local name="$1" base_url="$2"
  local url="${base_url%/}/readyz"
  echo ">> health check: ${name} ${url}"
  local attempt
  for attempt in $(seq 1 30); do
    local code
    code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "${url}" || echo 000)"
    if [[ "${code}" == "200" ]]; then
      echo "   ${name} healthy (200) after ${attempt} attempt(s)"
      return 0
    fi
    echo "   ${name} not ready yet (http ${code}); attempt ${attempt}/30"
    sleep 5
  done
  echo "error: ${name} failed health check at ${url}" >&2
  return 1
}

readyz_check "${API_SERVICE}" "${API_URL}"
readyz_check "${WEB_SERVICE}" "${WEB_URL}"

echo ">> deploy complete"
echo "   api: ${API_URL}"
echo "   web: ${WEB_URL}"

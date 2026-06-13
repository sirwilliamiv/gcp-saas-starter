#!/usr/bin/env bash
# doctor.sh — preflight checks for the secrets workflow.
#
# Verifies that the tooling and references required by push-gcp.sh are in place
# BEFORE any secret value is touched. Prints a PASS/MISSING checklist of NAMES
# only — never a secret value. Exits non-zero if anything required is missing.
#
# 1Password (op) is the source of truth for secret VALUES. Google Secret Manager
# only holds containers (created by terraform). This script confirms we can reach
# both sides without reading any value.
#
# Usage:
#   bin/secrets/doctor.sh --app demo-app --env dev [--project demo-app-dev]
#   APP=demo-app ENV=dev GCP_PROJECT=demo-app-dev bin/secrets/doctor.sh
#
# Flags:
#   --app <name>       app name (kebab); also via $APP
#   --env <env>        dev|staging|prod; also via $ENV
#   --project <id>     GCP project id; also via $GCP_PROJECT (optional; falls back
#                      to the active gcloud config project)
#   --op-vault <name>  1Password vault holding the item; also via $OP_VAULT
#                      (default: gcp-saas-starter)
#   --op-item <name>   1Password item holding the fields; also via $OP_ITEM
#                      (default: <app>-<env>)
#   -h, --help         show this help and exit 0

set -euo pipefail

APP="${APP:-}"
ENV="${ENV:-}"
GCP_PROJECT="${GCP_PROJECT:-}"
OP_VAULT="${OP_VAULT:-gcp-saas-starter}"
OP_ITEM="${OP_ITEM:-}"

usage() {
  sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --app)      APP="${2:-}"; shift 2 ;;
    --env)      ENV="${2:-}"; shift 2 ;;
    --project)  GCP_PROJECT="${2:-}"; shift 2 ;;
    --op-vault) OP_VAULT="${2:-}"; shift 2 ;;
    --op-item)  OP_ITEM="${2:-}"; shift 2 ;;
    -h|--help)  usage; exit 0 ;;
    *) echo "doctor: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

fail=0

check() {
  # check "<label>" <status 0|1>  — status 0 = PASS, non-zero = MISSING
  local label="$1" status="$2"
  if [ "$status" -eq 0 ]; then
    printf '  [PASS]    %s\n' "$label"
  else
    printf '  [MISSING] %s\n' "$label"
    fail=1
  fi
}

echo "secrets doctor — checklist (names only, never values)"
echo

# --- required inputs ---------------------------------------------------------
[ -n "$APP" ] && check "APP set" 0 || check "APP set (pass --app or \$APP)" 1
[ -n "$ENV" ] && check "ENV set" 0 || check "ENV set (pass --env or \$ENV)" 1

if [ -n "$ENV" ]; then
  case "$ENV" in
    dev|staging|prod) check "ENV is one of dev|staging|prod" 0 ;;
    *)                check "ENV is one of dev|staging|prod (got: $ENV)" 1 ;;
  esac
fi

# default op item once APP/ENV are known
if [ -z "$OP_ITEM" ] && [ -n "$APP" ] && [ -n "$ENV" ]; then
  OP_ITEM="${APP}-${ENV}"
fi

# --- op CLI ------------------------------------------------------------------
if command -v op >/dev/null 2>&1; then
  check "op (1Password CLI) installed" 0
  if op whoami >/dev/null 2>&1; then
    check "op signed in (op whoami)" 0
    op_ok=1
  else
    check "op signed in — run: eval \$(op signin)" 1
    op_ok=0
  fi
else
  check "op (1Password CLI) installed" 1
  op_ok=0
fi

# --- gcloud CLI --------------------------------------------------------------
if command -v gcloud >/dev/null 2>&1; then
  check "gcloud installed" 0
  if [ -z "$GCP_PROJECT" ]; then
    GCP_PROJECT="$(gcloud config get-value project 2>/dev/null || true)"
    [ "$GCP_PROJECT" = "(unset)" ] && GCP_PROJECT=""
  fi
  if [ -n "$GCP_PROJECT" ]; then
    check "GCP project resolved: $GCP_PROJECT" 0
  else
    check "GCP project set (pass --project or run: gcloud config set project <id>)" 1
  fi
else
  check "gcloud installed" 1
fi

# --- 1Password item/vault existence (names only) -----------------------------
if [ "${op_ok:-0}" -eq 1 ] && [ -n "$OP_VAULT" ]; then
  if op vault get "$OP_VAULT" >/dev/null 2>&1; then
    check "op vault exists: $OP_VAULT" 0
    if [ -n "$OP_ITEM" ]; then
      if op item get "$OP_ITEM" --vault "$OP_VAULT" >/dev/null 2>&1; then
        check "op item exists: $OP_VAULT/$OP_ITEM" 0
      else
        check "op item exists: $OP_VAULT/$OP_ITEM" 1
      fi
    fi
  else
    check "op vault exists: $OP_VAULT" 1
  fi
elif [ -n "$OP_VAULT" ]; then
  check "op vault exists: $OP_VAULT (skipped — op not signed in)" 1
fi

echo
if [ "$fail" -ne 0 ]; then
  echo "RESULT: MISSING items above. Fix them before running push-gcp.sh." >&2
  exit 1
fi
echo "RESULT: all required checks PASS."

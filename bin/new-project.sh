#!/usr/bin/env bash
#
# new-project.sh — generate a new gcp-saas-starter project from scaffold/.
#
# Usage:
#   bin/new-project.sh <app-name> [--prefix P] [--region R] \
#       [--github-owner O] [--github-repo Rname] [--dest DIR]
#
# Copies scaffold/ to DIR (default ~/Desktop/code/<app-name>), replaces all
# generation tokens, then fails closed if any __TOKEN__ remains.
#
set -euo pipefail

# --- locate repo (this script lives in <repo>/bin) -------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"
SCAFFOLD_DIR="${REPO_ROOT}/scaffold"
TOKENS_FILE="${SCAFFOLD_DIR}/.tokens.json"

die() { echo "error: $*" >&2; exit 1; }
usage() {
  cat >&2 <<'EOF'
Usage: new-project.sh <app-name> [--prefix P] [--region R]
                       [--github-owner O] [--github-repo Rname] [--dest DIR]

  <app-name>          kebab-case name (required). Used for service/secret/label names.
  --prefix P          GCP project id prefix.        (default: <app-name>)
  --region R          default GCP region.            (default: us-central1)
  --github-owner O    GitHub owner/org for CI + WIF. (default: <app-name>)
  --github-repo Rname GitHub repository name.        (default: <app-name>)
  --dest DIR          output directory.              (default: ~/Desktop/code/<app-name>)
EOF
  exit 1
}

# --- parse args ------------------------------------------------------------
APP_NAME=""
PREFIX=""
REGION="us-central1"
GH_OWNER=""
GH_REPO=""
DEST=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage ;;
    --prefix)       [[ $# -ge 2 ]] || die "--prefix needs a value"; PREFIX="$2"; shift 2 ;;
    --region)       [[ $# -ge 2 ]] || die "--region needs a value"; REGION="$2"; shift 2 ;;
    --github-owner) [[ $# -ge 2 ]] || die "--github-owner needs a value"; GH_OWNER="$2"; shift 2 ;;
    --github-repo)  [[ $# -ge 2 ]] || die "--github-repo needs a value"; GH_REPO="$2"; shift 2 ;;
    --dest)         [[ $# -ge 2 ]] || die "--dest needs a value"; DEST="$2"; shift 2 ;;
    --) shift; break ;;
    -*) die "unknown flag: $1" ;;
    *)
      if [[ -z "${APP_NAME}" ]]; then
        APP_NAME="$1"; shift
      else
        die "unexpected argument: $1"
      fi
      ;;
  esac
done

# --- validate --------------------------------------------------------------
[[ -n "${APP_NAME}" ]] || { echo "error: <app-name> is required" >&2; usage; }
[[ "${APP_NAME}" =~ ^[a-z][a-z0-9-]*$ ]] || \
  die "app-name must be kebab-case ([a-z][a-z0-9-]*): '${APP_NAME}'"

[[ -d "${SCAFFOLD_DIR}" ]] || die "scaffold dir not found: ${SCAFFOLD_DIR}"
[[ -f "${TOKENS_FILE}" ]] || die "tokens file not found: ${TOKENS_FILE}"

# defaults derived from app-name
PREFIX="${PREFIX:-${APP_NAME}}"
GH_OWNER="${GH_OWNER:-${APP_NAME}}"
GH_REPO="${GH_REPO:-${APP_NAME}}"
DEST="${DEST:-${HOME}/Desktop/code/${APP_NAME}}"

[[ -n "${REGION}" ]] || die "--region cannot be empty"

if [[ -e "${DEST}" ]]; then
  if [[ -d "${DEST}" && -n "$(ls -A "${DEST}" 2>/dev/null)" ]]; then
    die "destination already exists and is not empty: ${DEST}"
  fi
fi

echo ">> generating project '${APP_NAME}'"
echo "   prefix       = ${PREFIX}"
echo "   region       = ${REGION}"
echo "   github owner = ${GH_OWNER}"
echo "   github repo  = ${GH_REPO}"
echo "   dest         = ${DEST}"

# --- copy scaffold (excluding build artifacts) -----------------------------
mkdir -p "${DEST}"
# Use find to copy everything except node_modules / .terraform / dist trees.
( cd "${SCAFFOLD_DIR}" && \
  find . \
    \( -type d \( -name node_modules -o -name .terraform -o -name dist \) -prune \) -o \
    \( -type f -print \) | while IFS= read -r rel; do
      rel="${rel#./}"
      mkdir -p "${DEST}/$(dirname "${rel}")"
      cp -p "${SCAFFOLD_DIR}/${rel}" "${DEST}/${rel}"
    done )

# --- copy app-agnostic infra + portfolio validator -------------------------
# terraform/ and schema/ live at the template root (outside scaffold/) but a
# generated project needs its own copy of both to deploy and to run
# `make validate` / `make portfolio-register`. They contain generation tokens
# in tfvars/examples that the replacement pass below fills in.
for shared in terraform schema; do
  [[ -d "${REPO_ROOT}/${shared}" ]] || die "${shared}/ not found in template: ${REPO_ROOT}/${shared}"
  cp -R "${REPO_ROOT}/${shared}" "${DEST}/${shared}"
done
# Drop any provider/state artifacts the template accumulated locally.
find "${DEST}/terraform" -type d -name .terraform -prune -exec rm -rf {} + 2>/dev/null || true
find "${DEST}/terraform" -type f \( -name '*.tfstate' -o -name '*.tfstate.*' \) -delete 2>/dev/null || true

# --- token replacement -----------------------------------------------------
# bsd sed (macOS) requires an explicit (empty) backup suffix: sed -i ''.
replace_token() {
  local token="$1" value="$2"
  # Only touch regular files; skip binaries gracefully by relying on text scaffold.
  find "${DEST}" \
    \( -type d \( -name node_modules -o -name .terraform -o -name dist -o -name .git \) -prune \) -o \
    -type f -print0 | while IFS= read -r -d '' f; do
      # Escape sed-special chars in the value.
      local esc
      esc="$(printf '%s' "${value}" | sed -e 's/[\/&|]/\\&/g')"
      sed -i '' "s|${token}|${esc}|g" "${f}"
    done
}

replace_token "__APP_NAME__"      "${APP_NAME}"
replace_token "__PROJECT_PREFIX__" "${PREFIX}"
replace_token "__REGION__"        "${REGION}"
replace_token "__GITHUB_OWNER__"  "${GH_OWNER}"
replace_token "__GITHUB_REPO__"   "${GH_REPO}"

# --- leftover-token guard (fail closed) ------------------------------------
echo ">> scanning for leftover tokens"
LEFTOVERS="$(grep -REn '__[A-Z_]+__' "${DEST}" \
  --exclude-dir=node_modules --exclude-dir=.terraform \
  --exclude-dir=dist --exclude-dir=.git 2>/dev/null || true)"

if [[ -n "${LEFTOVERS}" ]]; then
  echo "error: unreplaced tokens remain in generated project:" >&2
  echo "${LEFTOVERS}" >&2
  exit 2
fi

# --- next-steps runbook ----------------------------------------------------
cat <<EOF

✅ Generated '${APP_NAME}' at ${DEST}

Next steps:
  1. cd ${DEST}
  2. git init && git add -A && git commit -m "chore: scaffold ${APP_NAME}"
  3. Create the GitHub repo:  ${GH_OWNER}/${GH_REPO}
  4. Install deps:            pnpm install
  5. Fill secret SLOTS in .env.example -> .env (never commit real values).
  6. Bootstrap infra:         see terraform/bootstrap and terraform/envs.
  7. Validate locally:        make validate
  8. Deploy dev:              see deploy.sh / cloudbuild.*.yaml

Region: ${REGION} | Project prefix: ${PREFIX} (-> ${PREFIX}-dev|staging|prod)
EOF

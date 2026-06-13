#!/usr/bin/env bash
# push-gcp.sh — push secret VALUES from 1Password into Google Secret Manager.
#
# For a given app + env + project, this reads a defined set of secret values from
# 1Password (op) and creates a NEW version on each pre-existing Secret Manager
# container named "<app>-<key>".
#
# SECURITY (non-negotiable):
#   - Values flow ONLY: `op read <ref>`  ->  pipe (stdin)  ->
#       `gcloud secrets versions add <name> --data-file=-`.
#   - A value NEVER lands in a shell variable, a temp file, command-line args,
#     `set -x` trace, or the terminal. We confirm by NAME only.
#   - Containers are owned by terraform. If a container is missing, this script
#     reports the NAME and tells you to run terraform — it never creates one.
#
# Usage:
#   bin/secrets/push-gcp.sh --app demo-app --env dev --project demo-app-dev
#   bin/secrets/push-gcp.sh --app demo-app --env dev --project demo-app-dev \
#       --only database-url,database-direct-url
#   bin/secrets/push-gcp.sh ... --dry-run        # show names + op refs, push nothing
#
# Flags:
#   --app <name>       app name (kebab); also $APP
#   --env <env>        dev|staging|prod; also $ENV
#   --project <id>     GCP project id; also $GCP_PROJECT
#   --op-vault <name>  1Password vault; also $OP_VAULT  (default: gcp-saas-starter)
#   --op-item <name>   1Password item;  also $OP_ITEM   (default: <app>-<env>)
#   --only <k1,k2>     comma-separated subset of keys to push (default: all defined)
#   --dry-run          print planned names + op refs, push nothing
#   -h, --help         help
#
# Secret key set managed here (key  ->  op field name):
#   The Secret Manager name is "<app>-<key>". The op reference resolved is
#   op://<vault>/<item>/<field>. By default field == key, so e.g. key
#   "database-url" reads op://gcp-saas-starter/demo-app-dev/database-url and
#   writes container "demo-app-database-url".

set -euo pipefail

APP="${APP:-}"
ENV="${ENV:-}"
GCP_PROJECT="${GCP_PROJECT:-}"
OP_VAULT="${OP_VAULT:-gcp-saas-starter}"
OP_ITEM="${OP_ITEM:-}"
ONLY=""
DRY_RUN=0

usage() { sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'; }

# ---- The defined secret key set --------------------------------------------
# These are the runtime secrets wired into Cloud Run via --set-secrets. Keys are
# the "<key>" half of the "<app>-<key>" Secret Manager name. The op field name
# defaults to the same string. Only keys present here are ever touched.
SECRET_KEYS=(
  "database-url"
  "database-direct-url"
)
# Optional keys: pushed only when explicitly selected via --only, since not every
# app wires every integration. Names still follow "<app>-<key>".
OPTIONAL_KEYS=(
  "stripe-secret-key"
  "stripe-webhook-secret"
  "google-client-id"
  "google-client-secret"
)

while [ "$#" -gt 0 ]; do
  case "$1" in
    --app)      APP="${2:-}"; shift 2 ;;
    --env)      ENV="${2:-}"; shift 2 ;;
    --project)  GCP_PROJECT="${2:-}"; shift 2 ;;
    --op-vault) OP_VAULT="${2:-}"; shift 2 ;;
    --op-item)  OP_ITEM="${2:-}"; shift 2 ;;
    --only)     ONLY="${2:-}"; shift 2 ;;
    --dry-run)  DRY_RUN=1; shift ;;
    -h|--help)  usage; exit 0 ;;
    *) echo "push-gcp: unknown argument: $1" >&2; usage >&2; exit 2 ;;
  esac
done

die() { echo "push-gcp: $*" >&2; exit 1; }

[ -n "$APP" ] || die "missing --app (or \$APP)"
[ -n "$ENV" ] || die "missing --env (or \$ENV)"
case "$ENV" in dev|staging|prod) ;; *) die "ENV must be dev|staging|prod (got: $ENV)";; esac
[ -n "$GCP_PROJECT" ] || die "missing --project (or \$GCP_PROJECT)"
[ -n "$OP_ITEM" ] || OP_ITEM="${APP}-${ENV}"

command -v op >/dev/null 2>&1 || die "op (1Password CLI) not installed"
command -v gcloud >/dev/null 2>&1 || die "gcloud not installed"
# A dry run only prints planned names + op refs; it touches neither op nor gcloud,
# so we don't require an active op session for it.
if [ "$DRY_RUN" -eq 0 ]; then
  op whoami >/dev/null 2>&1 || die "op not signed in — run: eval \$(op signin)"
fi

# ---- Resolve the list of keys to push --------------------------------------
keys_to_push=()
if [ -n "$ONLY" ]; then
  # honor explicit subset; allow optional keys to be named here
  IFS=',' read -r -a requested <<<"$ONLY"
  known=("${SECRET_KEYS[@]}" "${OPTIONAL_KEYS[@]}")
  for r in "${requested[@]}"; do
    r="$(printf '%s' "$r" | tr -d '[:space:]')"
    [ -n "$r" ] || continue
    match=0
    for k in "${known[@]}"; do [ "$k" = "$r" ] && match=1 && break; done
    [ "$match" -eq 1 ] || die "unknown key in --only: $r"
    keys_to_push+=("$r")
  done
else
  keys_to_push=("${SECRET_KEYS[@]}")
fi

[ "${#keys_to_push[@]}" -gt 0 ] || die "no keys selected to push"

echo "push-gcp — app=$APP env=$ENV project=$GCP_PROJECT"
echo "op source: op://$OP_VAULT/$OP_ITEM/<field>"
echo "keys (names only): ${keys_to_push[*]}"
echo

rc=0
for key in "${keys_to_push[@]}"; do
  sm_name="${APP}-${key}"
  op_ref="op://${OP_VAULT}/${OP_ITEM}/${key}"

  if [ "$DRY_RUN" -eq 1 ]; then
    printf '  [PLAN] %-40s <- %s\n' "$sm_name" "$op_ref"
    continue
  fi

  # Container must already exist (terraform owns it). Never create it here.
  if ! gcloud secrets describe "$sm_name" --project "$GCP_PROJECT" >/dev/null 2>&1; then
    printf '  [SKIP] %-40s container missing — run terraform first\n' "$sm_name" >&2
    rc=1
    continue
  fi

  # Verify the op field is readable WITHOUT capturing the value: --no-newline to
  # stdout is the read; here we only check exit status via a discard read of the
  # reference's existence. We do this by attempting the real pipe below; a failed
  # op read aborts that secret only.
  #
  # The value never touches a variable or temp file: op writes to the pipe, gcloud
  # consumes stdin. pipefail makes a failure on either side fail the secret.
  if op read --no-newline "$op_ref" 2>/dev/null \
       | gcloud secrets versions add "$sm_name" \
           --project "$GCP_PROJECT" \
           --data-file=- >/dev/null 2>&1; then
    printf '  [OK]   %-40s new version added\n' "$sm_name"
  else
    printf '  [FAIL] %-40s op read or version add failed (field: %s)\n' \
      "$sm_name" "$op_ref" >&2
    rc=1
  fi
done

echo
if [ "$DRY_RUN" -eq 1 ]; then
  echo "RESULT: dry run — nothing pushed."
  exit 0
fi
if [ "$rc" -ne 0 ]; then
  echo "RESULT: one or more secrets failed/skipped (see above)." >&2
  exit 1
fi
echo "RESULT: all selected secrets pushed (new versions created)."

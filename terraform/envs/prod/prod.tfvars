# prod environment. Replace placeholder ids/images before apply.
project_id = "__PROJECT_PREFIX__-prod"
region     = "__REGION__"
app        = "__APP_NAME__"
env        = "prod"
owner      = "billy@proedu.me"

# From bootstrap outputs: runtime_sa_emails["prod"] / web_runtime_sa_emails["prod"]
runtime_service_account_email     = "__APP_NAME__-run@__PROJECT_PREFIX__-prod.iam.gserviceaccount.com"
web_runtime_service_account_email = "__APP_NAME__-web@__PROJECT_PREFIX__-prod.iam.gserviceaccount.com"

# Artifact Registry images (__REGION__-docker.pkg.dev/<project>/app/<service>:<tag>)
api_image = "__REGION__-docker.pkg.dev/__PROJECT_PREFIX__-prod/app/__APP_NAME__-api:latest"
web_image = "__REGION__-docker.pkg.dev/__PROJECT_PREFIX__-prod/app/__APP_NAME__-web:latest"

# Scaling: prod = always at least one warm instance.
min_instances = 1
max_instances = 4

# Public access. Set false in orgs with Domain Restricted Sharing (then invoke via IAM/IAP).
allow_unauthenticated_api = true
allow_unauthenticated_web = true

# Uptime checks + email alerting ("" disables). On by default in prod.
alert_email = "billy@proedu.me"

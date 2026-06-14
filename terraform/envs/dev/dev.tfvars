# dev environment. Replace placeholder ids/images before apply.
project_id = "__PROJECT_PREFIX__-dev"
region     = "__REGION__"
app        = "__APP_NAME__"
env        = "dev"
owner      = "billy@proedu.me"

# From bootstrap output: runtime_sa_emails["dev"]
runtime_service_account_email = "__APP_NAME__-run@__PROJECT_PREFIX__-dev.iam.gserviceaccount.com"

# Artifact Registry images (__REGION__-docker.pkg.dev/<project>/app/<service>:<tag>)
api_image = "__REGION__-docker.pkg.dev/__PROJECT_PREFIX__-dev/app/__APP_NAME__-api:latest"
web_image = "__REGION__-docker.pkg.dev/__PROJECT_PREFIX__-dev/app/__APP_NAME__-web:latest"

# Scaling: dev = scale to zero.
min_instances = 0
max_instances = 4

# Public access. Set false in orgs with Domain Restricted Sharing (then invoke via IAM/IAP).
allow_unauthenticated = true

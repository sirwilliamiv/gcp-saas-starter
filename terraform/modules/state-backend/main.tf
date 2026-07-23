resource "google_storage_bucket" "state" {
  name     = var.bucket_name
  project  = var.project_id
  location = var.location

  uniform_bucket_level_access = true
  force_destroy               = false

  versioning {
    enabled = true
  }

  # Cap noncurrent state-version retention so the bucket doesn't grow forever.
  # The live object is never affected; only superseded versions expire.
  lifecycle_rule {
    action {
      type = "Delete"
    }
    condition {
      with_state                 = "ARCHIVED"
      days_since_noncurrent_time = var.noncurrent_version_retention_days
    }
  }

  labels = var.labels

  lifecycle {
    prevent_destroy = true
  }
}

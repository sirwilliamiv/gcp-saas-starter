output "uptime_check_ids" {
  description = "Uptime check ids keyed by check name."
  value       = { for k, v in google_monitoring_uptime_check_config.this : k => v.uptime_check_id }
}

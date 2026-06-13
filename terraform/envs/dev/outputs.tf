output "api_url" {
  description = "URL of the api Cloud Run service."
  value       = module.api.url
}

output "web_url" {
  description = "URL of the web Cloud Run service."
  value       = module.web.url
}

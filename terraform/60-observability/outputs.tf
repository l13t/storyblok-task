output "alerts_topic_arn" {
  description = "SNS topic for alarm notifications."
  value       = module.alerts.topic_arn
}

output "prometheus_workspace_arn" {
  description = "Amazon Managed Prometheus workspace ARN (the GitHub release role may query it)."
  value       = module.prometheus.workspace_arn
}

output "prometheus_endpoint" {
  description = "Amazon Managed Prometheus endpoint (GitHub variable AMP_ENDPOINT)."
  value       = module.prometheus.workspace_prometheus_endpoint
}

output "logs_bucket_name" {
  description = "S3 bucket where Loki keeps the logs."
  value       = module.logs_bucket.s3_bucket_id
}

output "log_retention_days" {
  description = "How many days Loki keeps application logs."
  value       = var.log_retention_days
}

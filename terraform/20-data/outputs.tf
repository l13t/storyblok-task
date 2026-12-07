output "db_address" {
  description = "Hostname of the PostgreSQL instance."
  value       = module.db.db_instance_address
}

output "db_port" {
  description = "Port of the PostgreSQL instance."
  value       = module.db.db_instance_port
}

output "db_name" {
  description = "Name of the application database."
  value       = module.db.db_instance_name
}

output "db_master_secret_arn" {
  description = "ARN of the RDS-managed Secrets Manager secret with the master credentials."
  value       = module.db.db_instance_master_user_secret_arn
}

output "redis_primary_endpoint" {
  description = "Primary endpoint address of the Redis replication group (TLS)."
  value       = aws_elasticache_replication_group.this.primary_endpoint_address
}

output "redis_port" {
  description = "Port of the Redis replication group."
  value       = aws_elasticache_replication_group.this.port
}

output "redis_auth_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the Redis AUTH token (plain string)."
  value       = module.redis_auth_secret.secret_arn
}

output "data_kms_key_arn" {
  description = "ARN of the data-tier CMK. External Secrets needs kms:Decrypt on it to read the secrets."
  value       = module.data_kms.key_arn
}

output "db_client_sg_id" {
  description = "Karpenter attaches this security group to app nodes so they can reach PostgreSQL."
  value       = module.db_client_sg.id
}

output "redis_client_sg_id" {
  description = "Karpenter attaches this security group to app nodes so they can reach Redis."
  value       = module.redis_client_sg.id
}

output "db_resource_id" {
  description = "Resource id of the PostgreSQL instance. IAM policies for rds-db:connect need it."
  value       = module.db.db_instance_resource_id
}

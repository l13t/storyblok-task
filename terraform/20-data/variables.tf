variable "region" {
  description = "AWS region for all resources in this stack."
  type        = string
  default     = "eu-central-1"
}

variable "state_bucket" {
  description = "S3 bucket holding the Terraform state of all stacks."
  type        = string
  default     = "cloudnova-prod-tfstate"
}

variable "db_instance_class" {
  description = "RDS instance class for PostgreSQL."
  type        = string
  default     = "db.m7g.large"
}

variable "db_allocated_storage" {
  description = "Initial RDS storage in GiB."
  type        = number
  default     = 100
}

variable "db_max_allocated_storage" {
  description = "Upper limit in GiB for RDS storage autoscaling."
  type        = number
  default     = 500
}

variable "db_name" {
  description = "Name of the application database."
  type        = string
  default     = "cloudnova"
}

variable "db_enhanced_monitoring_interval" {
  description = "Enhanced monitoring interval in seconds (0 disables it and skips the IAM role)."
  type        = number
  default     = 60
}

variable "redis_node_type" {
  description = "ElastiCache node type for Redis."
  type        = string
  default     = "cache.m7g.large"
}

variable "redis_auth_token_version" {
  description = "Bump to generate and apply a new Redis AUTH token (write-only arguments only change when this changes)."
  type        = number
  default     = 1
}

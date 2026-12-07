variable "region" {
  description = "AWS region."
  type        = string
  default     = "eu-central-1"
}

variable "state_bucket" {
  description = "S3 bucket holding Terraform state of all stacks."
  type        = string
  default     = "cloudnova-prod-tfstate"
}

variable "certificate_arn" {
  description = "ACM certificate ARN for the public HTTPS listener (issued and DNS-validated outside this stack)."
  type        = string
}

variable "api_hostname" {
  description = "Public hostname of the api."
  type        = string
  default     = "api.cloudnova.example"
}

variable "alb_log_retention_days" {
  description = "Days to keep ALB access logs."
  type        = number
  default     = 90
}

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

variable "alert_email" {
  description = "Optional e-mail subscribed to the alerts topic. Empty string = no subscription."
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "How many days Loki keeps application logs."
  type        = number
  default     = 30
}

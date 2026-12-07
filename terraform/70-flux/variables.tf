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

variable "github_repository" {
  description = "GitHub repository whose release workflows may sign manifests, as owner/name."
  type        = string
  default     = "cloudnova/platform"
}

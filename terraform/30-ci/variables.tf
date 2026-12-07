variable "region" {
  description = "AWS region for all resources."
  type        = string
  default     = "eu-central-1"
}

variable "state_bucket" {
  description = "S3 bucket holding Terraform state for all stacks."
  type        = string
  default     = "cloudnova-prod-tfstate"
}

variable "github_repository" {
  description = "GitHub repository (owner/name) allowed to assume the CI roles via OIDC."
  type        = string
  default     = "cloudnova/platform"
}

variable "github_oidc_sub_prefix" {
  description = "OIDC subject prefix the repo's tokens carry. null = legacy \"repo:<github_repository>\". Repos using GitHub's ID-based subject format must set it; check with: gh api repos/OWNER/REPO/actions/oidc/customization/sub"
  type        = string
  default     = null
}

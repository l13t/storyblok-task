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

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.36"
}

variable "admin_role_arn" {
  description = "IAM role (SSO) with cluster admin access, for the platform team."
  type        = string
}

variable "addon_versions" {
  description = "Exact EKS add-on versions. Pick them with `aws eks describe-addon-versions`; null uses the AWS default for the cluster version."
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "Retention in days for control plane logs."
  type        = number
  default     = 90
}

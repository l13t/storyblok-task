variable "region" {
  description = "AWS region for all resources in this stack."
  type        = string
  default     = "eu-central-1"
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC. Subnets are carved from it with cidrsubnet()."
  type        = string
  default     = "10.20.0.0/16"
}

variable "flow_log_retention_days" {
  description = "Retention in days for the VPC flow log group."
  type        = number
  default     = 90
}

variable "interface_endpoint_services" {
  description = "AWS services reached through interface VPC endpoints from the app subnets."
  type        = list(string)
  default     = ["ecr.api", "ecr.dkr", "logs", "secretsmanager", "ssm", "kms", "sts", "eks-auth", "aps-workspaces"]
}

# Pinned list instead of a data source: the AZ set must not change under us
# when AWS adds a zone (that would re-plan every subnet).
variable "azs" {
  description = "Exactly three availability zones, one per subnet of each tier."
  type        = list(string)
  default     = ["eu-central-1a", "eu-central-1b", "eu-central-1c"]

  validation {
    condition     = length(var.azs) == 3
    error_message = "Exactly three AZs are required."
  }
}

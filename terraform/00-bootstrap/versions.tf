# First run (the state bucket does not exist yet):
#   1. Use local state via an override file (Terraform merges *_override.tf over backend.tf):
#        printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf
#        terraform init && terraform apply
#   2. Move the state into the bucket it just created:
#        rm backend_override.tf
#        terraform init -migrate-state
#   3. Delete the local terraform.tfstate* files once the migration is confirmed.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "cloudnova"
      Environment = "prod"
      ManagedBy   = "terraform"
      Stack       = "00-bootstrap"
    }
  }
}

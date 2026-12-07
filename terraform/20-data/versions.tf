terraform {
  # 1.11.1+: write-only arguments and the rds module.
  required_version = ">= 1.11.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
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
      Stack       = "20-data"
    }
  }
}

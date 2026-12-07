locals {
  name = "cloudnova-prod"
}

# One CMK for the data tier: RDS storage, Performance Insights, the RDS master
# secret, Redis at rest and the Redis AUTH secret. External Secrets gets
# kms:Decrypt on it (50-eks) to read the secrets.
#
# Module default policy (account root only): AWS services use the key through
# grants, and IAM policies in other stacks decide who may decrypt.
module "data_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description = "${local.name} data tier (RDS, ElastiCache, secrets)"
  aliases     = ["${local.name}-data"]
}

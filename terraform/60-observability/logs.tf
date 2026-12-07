# Storage for application logs. Loki runs in the cluster (k8s/infrastructure/controllers/loki.yaml)
# and keeps the logs in this bucket.

module "logs_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description = "${local.name} application logs (Loki)"
  aliases     = ["${local.name}-logs"]
}

module "logs_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.18.0"

  bucket                   = "${local.name}-logs-${data.aws_caller_identity.current.account_id}"
  control_object_ownership = true # BucketOwnerEnforced (module default)

  # Loki deletes old logs itself (compactor). Versioning would keep deleted chunks and
  # break that, so it stays off; the lifecycle rule is only a safety net.
  versioning = { enabled = false }

  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = module.logs_kms.key_arn
      }
      bucket_key_enabled = true # fewer KMS calls: Loki writes many small objects
    }
  }

  lifecycle_rule = [{
    id                                     = "expire"
    enabled                                = true
    expiration                             = { days = var.log_retention_days + 7 }
    abort_incomplete_multipart_upload_days = 1
  }]

  attach_deny_insecure_transport_policy = true
}

module "loki_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-loki"
  use_name_prefix = false
  description     = "Loki: read and write logs in the logs bucket."

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "Bucket"
      actions   = ["s3:ListBucket"]
      resources = [module.logs_bucket.s3_bucket_arn]
    },
    {
      sid       = "Objects"
      actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
      resources = ["${module.logs_bucket.s3_bucket_arn}/*"]
    },
    {
      sid       = "Encrypt"
      actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
      resources = [module.logs_kms.key_arn]
    },
  ]

  associations = {
    this = {
      cluster_name    = local.eks.cluster_name
      namespace       = "monitoring"
      service_account = "loki"
    }
  }
}

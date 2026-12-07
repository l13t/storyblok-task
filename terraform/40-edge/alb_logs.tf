# ALB access logs.

# ELB log delivery account for this region (eu-central-1 predates the service-principal model).
data "aws_elb_service_account" "this" {}

# Scoped to our own log prefix. The module's attach_elb_log_delivery_policy
# would allow writes to the whole bucket.
data "aws_iam_policy_document" "alb_logs" {
  statement {
    sid       = "ElbLogDelivery"
    actions   = ["s3:PutObject"]
    resources = ["arn:aws:s3:::${local.alb_logs_bucket}/alb/AWSLogs/${data.aws_caller_identity.current.account_id}/*"]
    principals {
      type        = "AWS"
      identifiers = [data.aws_elb_service_account.this.arn]
    }
  }
}

locals {
  alb_logs_bucket = "${local.name}-alb-logs-${data.aws_caller_identity.current.account_id}"
}

module "alb_logs_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.18.0"

  bucket                   = local.alb_logs_bucket
  control_object_ownership = true # BucketOwnerEnforced (module default)

  versioning = { enabled = true }

  # ALB access logs only support SSE-S3 (AES256). SSE-KMS makes log delivery fail silently.
  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = { sse_algorithm = "AES256" }
    }
  }

  lifecycle_rule = [{
    id                                     = "expire"
    enabled                                = true
    expiration                             = { days = var.alb_log_retention_days }
    noncurrent_version_expiration          = { noncurrent_days = 7 }
    abort_incomplete_multipart_upload_days = 1
  }]

  attach_deny_insecure_transport_policy = true
  attach_policy                         = true
  policy                                = data.aws_iam_policy_document.alb_logs.json
}

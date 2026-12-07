# Access-log bucket for the state bucket.
#
# S3 server access logging can only write to SSE-S3 buckets (not SSE-KMS), and a
# log bucket logging to itself would loop, hence AES256 and no logging here.
module "state_logs_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "5.18.0"

  bucket                   = "${local.name}-tfstate-logs"
  control_object_ownership = true # BucketOwnerEnforced (module default)

  versioning = { enabled = true }

  server_side_encryption_configuration = {
    rule = {
      apply_server_side_encryption_by_default = { sse_algorithm = "AES256" }
    }
  }

  lifecycle_rule = [{
    id                                     = "expire-access-logs"
    enabled                                = true
    expiration                             = { days = 365 }
    noncurrent_version_expiration          = { noncurrent_days = 30 }
    abort_incomplete_multipart_upload_days = 7
  }]

  attach_deny_insecure_transport_policy = true

  # Only S3 logging for the state bucket in this account may write here.
  attach_access_log_delivery_policy          = true
  access_log_delivery_policy_source_buckets  = [aws_s3_bucket.state.arn]
  access_log_delivery_policy_source_accounts = [data.aws_caller_identity.current.account_id]
}

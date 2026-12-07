# VPC flow logs -> CloudWatch Logs, encrypted with a dedicated CMK.

locals {
  flow_log_group = "/vpc/${local.name}/flow-logs"
}

module "flow_logs_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description = "${local.name} VPC flow logs"
  aliases     = ["${local.name}-flow-logs"]

  # Added to the module's default "account root" statement.
  # CloudWatch Logs may use the key only for this one log group.
  key_statements = [{
    sid       = "CloudWatchLogs"
    actions   = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
    resources = ["*"]
    principals = [{
      type        = "Service"
      identifiers = ["logs.${var.region}.amazonaws.com"]
    }]
    condition = [{
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:${local.flow_log_group}"]
    }]
  }]
}

# The module also creates the log group and a write role scoped to it
# (with an aws:SourceAccount guard).
module "flow_logs" {
  source  = "terraform-aws-modules/vpc/aws//modules/flow-log"
  version = "6.9.0"

  name         = local.name
  vpc_id       = module.vpc.vpc_id
  traffic_type = "ALL"

  cloudwatch_log_group_name              = local.flow_log_group
  cloudwatch_log_group_use_name_prefix   = false
  cloudwatch_log_group_retention_in_days = var.flow_log_retention_days
  cloudwatch_log_group_kms_key_id        = module.flow_logs_kms.key_arn

  iam_role_name            = "${local.name}-vpc-flow-logs"
  iam_role_use_name_prefix = false
}

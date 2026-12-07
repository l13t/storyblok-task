# Customer-managed key: the AWS-managed alias/aws/sns key policy does not let
# CloudWatch alarms publish, so notifications would be dropped silently.
module "alerts_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description = "${local.name} SNS alerts topic"
  aliases     = ["${local.name}-alerts"]

  # Added to the module's default "account root" statement.
  key_statements = [{
    sid       = "AlarmsPublish"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey*"]
    resources = ["*"]
    principals = [{
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com", "aps.amazonaws.com"]
    }]
    condition = [{
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }]
  }]
}

module "alerts" {
  source  = "terraform-aws-modules/sns/aws"
  version = "7.2.0"

  name              = "${local.name}-alerts"
  kms_master_key_id = module.alerts_kms.key_arn

  # Only CloudWatch alarms and Amazon Managed Prometheus in this account may publish.
  enable_default_topic_policy = false
  topic_policy_statements = {
    alarms = {
      sid     = "Alarms"
      actions = ["sns:Publish", "sns:GetTopicAttributes"]
      principals = [{
        type        = "Service"
        identifiers = ["cloudwatch.amazonaws.com", "aps.amazonaws.com"]
      }]
      condition = [{
        test     = "StringEquals"
        variable = "aws:SourceAccount"
        values   = [data.aws_caller_identity.current.account_id]
      }]
    }
  }

  subscriptions = var.alert_email == "" ? {} : {
    email = { protocol = "email", endpoint = var.alert_email }
  }
}

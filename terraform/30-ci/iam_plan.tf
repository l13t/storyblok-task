# ---------------------------------------------------------------------------
# Plan role: pull requests, read-only, for terraform plan
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "github_plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Any PR in this repo. Fork PRs do not get an OIDC token by default.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.sub_prefix}:pull_request"]
    }
  }
}

module "github_plan_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.12.0"

  name                 = "${local.name}-github-plan"
  use_name_prefix      = false
  description          = "GitHub Actions pull requests: terraform plan (read-only plus state lockfile)."
  max_session_duration = 3600

  source_trust_policy_documents = [data.aws_iam_policy_document.github_plan_trust.json]

  # plan has to refresh every resource type we manage; ReadOnlyAccess is the
  # pragmatic baseline. Secret material is denied explicitly below.
  policies = { ReadOnlyAccess = "arn:aws:iam::aws:policy/ReadOnlyAccess" }

  create_inline_policy           = true
  source_inline_policy_documents = [data.aws_iam_policy_document.github_plan.json]
}

data "aws_iam_policy_document" "github_plan" {
  statement {
    sid       = "DenySecretValues"
    effect    = "Deny"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["*"]
  }

  # SSM has no "WithDecryption" condition key. Denying KMS decrypt through SSM
  # blocks reading SecureString values; plain String parameters stay readable.
  statement {
    sid       = "DenySecureStringDecrypt"
    effect    = "Deny"
    actions   = ["kms:Decrypt"]
    resources = ["*"]

    condition {
      test     = "StringLike"
      variable = "kms:ViaService"
      values   = ["ssm.*.amazonaws.com"]
    }
  }

  statement {
    sid       = "StateList"
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket_arn]
  }

  statement {
    sid       = "StateRead"
    actions   = ["s3:GetObject"]
    resources = ["${local.state_bucket_arn}/*"]
  }

  # S3-native locking (use_lockfile) writes and deletes <key>.tflock next to
  # the state. The plan role may touch only those, never the state itself.
  statement {
    sid = "StateLock"
    actions = [
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = ["${local.state_bucket_arn}/*.tflock"]
  }

  statement {
    sid = "StateKms"
    actions = [
      "kms:Decrypt",
      "kms:Encrypt",
      "kms:GenerateDataKey",
    ]
    resources = [local.state_kms_key_arn]
  }
}

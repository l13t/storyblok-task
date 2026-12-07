# ---------------------------------------------------------------------------
# Release role: only the "prod" GitHub environment (protected, with reviewers)
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "github_release_trust" {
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

    # Jobs that declare `environment: prod` get this sub. Branch/tag rules for
    # who may deploy live on the GitHub environment.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.sub_prefix}:environment:prod"]
    }
  }
}

module "github_release_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.12.0"

  name                 = "${local.name}-github-release"
  use_name_prefix      = false
  description          = "GitHub Actions prod release: publish signed manifests, watch the rollout. No cluster access."
  max_session_duration = 3600

  source_trust_policy_documents = [data.aws_iam_policy_document.github_release_trust.json]

  create_inline_policy           = true
  source_inline_policy_documents = [data.aws_iam_policy_document.github_release.json]
}

data "aws_iam_policy_document" "github_release" {
  # Registry login. AWS does not support resource scoping for this action.
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Find the digest of the images that the build job pushed.
  statement {
    sid       = "ReadImages"
    actions   = ["ecr:DescribeImages"]
    resources = [for k in ["api", "worker"] : module.ecr[k].repository_arn]
  }

  # Publish a release (and its signature), or read an old one for rollback.
  statement {
    sid = "PublishManifests"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:ListImages",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [module.ecr["manifests"].repository_arn]
  }

  # Watch the canary through metrics. The workspace is created in a later stack and
  # its ID is random, so the statement is limited by the workspace tag.
  statement {
    sid       = "WatchRollout"
    actions   = ["aps:QueryMetrics"]
    resources = ["arn:aws:aps:${var.region}:${local.account_id}:workspace/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Project"
      values   = ["cloudnova"]
    }
  }
}

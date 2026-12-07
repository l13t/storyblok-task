# ---------------------------------------------------------------------------
# Build role: push to main only, ECR push on our two repos, nothing else.
# Build/scan actions run third-party code; they never hold deploy rights.
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "github_build_trust" {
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

    # Jobs on main without an environment. PR builds never get push rights.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.sub_prefix}:ref:refs/heads/main"]
    }
  }
}

# The trust policy is passed in as a document. The module's enable_github_oidc
# shortcut also allows sts:TagSession and checks aud with ForAllValues, which
# passes when the claim is missing.
module "github_build_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.12.0"

  name                 = "${local.name}-github-build"
  use_name_prefix      = false
  description          = "GitHub Actions on main: push images to the api/worker ECR repos."
  max_session_duration = 3600

  source_trust_policy_documents = [data.aws_iam_policy_document.github_build_trust.json]

  create_inline_policy           = true
  source_inline_policy_documents = [data.aws_iam_policy_document.github_build.json]
}

data "aws_iam_policy_document" "github_build" {
  # Registry login. AWS does not support resource scoping for this action.
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Push, plus DescribeImages to skip a rebuild when the commit tag already exists.
  # Tags are immutable, so this role cannot overwrite a released image.
  statement {
    sid = "EcrPush"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeImages",
    ]
    resources = [for k in ["api", "worker"] : module.ecr[k].repository_arn]
  }
}

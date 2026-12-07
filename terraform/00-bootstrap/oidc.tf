# ---------------------------------------------------------------------------
# GitHub Actions OIDC provider (roles that trust it live in 30-ci)
# ---------------------------------------------------------------------------

# No thumbprint_list: AWS validates GitHub's OIDC certificate against its own
# trusted CA store, so a pinned thumbprint is ignored and only adds rotation risk.
# Plain resource: the iam-oidc-provider module always pins thumbprints.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

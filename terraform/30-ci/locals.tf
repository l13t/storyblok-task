# GitHub Actions roles, assumed via the OIDC provider from 00-bootstrap.
# No long-lived AWS keys in GitHub.
#
# Three roles, one job each: build (push images), release (publish
# manifests for Flux), plan (PR terraform plan). This pipeline does NOT run
# terraform apply for infra stacks. Infra applies happen through a separate
# break-glass/apply role (or Atlantis/Digger later), not part of this stack.

locals {
  account_id = data.aws_caller_identity.current.account_id
  oidc_arn   = data.terraform_remote_state.bootstrap.outputs.github_oidc_provider_arn

  state_bucket_arn  = data.terraform_remote_state.bootstrap.outputs.state_bucket_arn
  state_kms_key_arn = data.terraform_remote_state.bootstrap.outputs.state_kms_key_arn

  # OIDC subject prefix. GitHub's legacy default is "repo:<owner>/<repo>"; repos
  # that use the newer ID-based subject format must set var.github_oidc_sub_prefix.
  sub_prefix = coalesce(var.github_oidc_sub_prefix, "repo:${var.github_repository}")
}

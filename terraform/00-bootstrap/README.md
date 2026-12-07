# 00-bootstrap

State storage and GitHub login. Apply this stack first; everything else depends on it.

## What is inside

- S3 bucket for Terraform state, with its own KMS key and protection from deletion
- S3 bucket for the state access logs
- GitHub OIDC provider, so GitHub Actions can use AWS without stored keys

**Reads state of:** none.

**First apply:** the bucket does not exist yet. Move `backend.tf` out of the way, apply with local state, put `backend.tf` back, then run `terraform init -migrate-state`.

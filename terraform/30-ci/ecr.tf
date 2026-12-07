locals {
  name = "cloudnova-prod"

  # Key = service, value = repository name (fixed names from the stack contract).
  repositories = {
    api    = "cloudnova/api"
    worker = "cloudnova/worker"
    # Kubernetes manifests of each release, as a signed OCI artifact that Flux pulls.
    manifests = "cloudnova/manifests"
  }
}

data "aws_caller_identity" "current" {}

# Module default key policy: account owns the key, IAM grants usage. ECR itself
# decrypts layers through grants it creates, so pullers need no kms:* perms.
module "ecr_kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "4.2.2"

  description             = "${local.name} ECR images"
  aliases                 = ["${local.name}-ecr"]
  deletion_window_in_days = 30
}

module "ecr" {
  source   = "terraform-aws-modules/ecr/aws"
  version  = "3.2.1"
  for_each = local.repositories

  repository_name = each.value
  # Immutable tags: a tag (git SHA) always points at the same image, so a
  # rollback can never pick up a different build. Deploys use the digest anyway.
  repository_image_tag_mutability = "IMMUTABLE"
  repository_image_scan_on_push   = true

  repository_encryption_type = "KMS"
  repository_kms_key         = module.ecr_kms.key_arn

  # Access is granted by IAM (CI, node and Flux roles); no repository policy.
  attach_repository_policy = false

  # Lower priority number is evaluated first. A tagStatus "any" rule must have
  # the highest number, so the untagged rule goes first.
  # 50 images is well beyond any realistic rollback window. Signatures count too, so
  # the manifests repository holds about 25 releases.
  repository_lifecycle_policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep only the last 50 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 50
        }
        action = { type = "expire" }
      },
    ]
  })
}

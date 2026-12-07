# IAM roles for pods. EKS Pod Identity gives each service account its own role.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

# api and worker log in to PostgreSQL with a short-lived IAM token instead of a password.
# Each role may log in only as the database user with the same name.
module "app_identity" {
  source   = "terraform-aws-modules/eks-pod-identity/aws"
  version  = "2.12.0"
  for_each = toset(["api", "worker"])

  name            = "${local.name}-${each.key}"
  use_name_prefix = false
  description     = "${each.key}: log in to PostgreSQL as database user ${each.key}."

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "DbConnect"
      actions   = ["rds-db:connect"]
      resources = ["arn:${data.aws_partition.current.partition}:rds-db:${var.region}:${data.aws_caller_identity.current.account_id}:dbuser:${local.data.db_resource_id}/${each.key}"]
    },
  ]

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "cloudnova"
      service_account = each.key
    }
  }
}

# The migration job changes the schema and creates the api and worker database users,
# so it logs in as the master user. It reads the password straight from Secrets Manager:
# the password never lands in a Kubernetes Secret.
module "migrate_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-migrate"
  use_name_prefix = false
  description     = "Migration job: read the database master password."

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "ReadMasterSecret"
      actions   = ["secretsmanager:GetSecretValue"]
      resources = [local.data.db_master_secret_arn]
    },
    {
      sid       = "DecryptMasterSecret"
      actions   = ["kms:Decrypt"]
      resources = [local.data.data_kms_key_arn]
    },
  ]

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "cloudnova"
      service_account = "migrate"
    }
  }
}

# The role is attached by the add-on itself (cluster.tf), so no association here.
module "ebs_csi_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-ebs-csi"
  use_name_prefix = false
  description     = "EBS CSI driver: disks for Prometheus and Loki."

  attach_aws_ebs_csi_policy = true
}

module "flux_source_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-flux-source"
  use_name_prefix = false
  description     = "Flux source-controller: pull release manifests from ECR."

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "EcrAuth"
      actions   = ["ecr:GetAuthorizationToken"]
      resources = ["*"] # no resource-level permissions
    },
    {
      sid       = "PullManifests"
      actions   = ["ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:BatchCheckLayerAvailability", "ecr:ListImages"]
      resources = [local.ci.ecr_manifests_repository_arn]
    },
  ]

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "flux-system"
      service_account = "source-controller"
    }
  }
}

module "lb_controller_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-lb-controller"
  use_name_prefix = false
  description     = "AWS Load Balancer Controller: register pods in one target group."

  # Narrower than the module preset: it may not change security groups.
  attach_custom_policy = true
  policy_statements = [
    {
      sid = "Read"
      actions = [
        "ec2:DescribeAvailabilityZones",
        "ec2:DescribeInstances",
        "ec2:DescribeSecurityGroups",
        "ec2:DescribeVpcs",
        "ec2:DescribeVpcPeeringConnections",
        "elasticloadbalancing:DescribeTargetGroups",
        "elasticloadbalancing:DescribeTargetHealth",
      ]
      resources = ["*"] # no resource-level permissions
    },
    {
      sid       = "RegisterTargets"
      actions   = ["elasticloadbalancing:RegisterTargets", "elasticloadbalancing:DeregisterTargets"]
      resources = [local.edge.envoy_target_group_arn]
    },
  ]

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

module "external_secrets_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.12.0"

  name            = "${local.name}-external-secrets"
  use_name_prefix = false
  description     = "External Secrets: read the Redis token."

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "ReadRedisToken"
      actions   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      resources = [local.data.redis_auth_secret_arn]
    },
    {
      sid       = "DecryptRedisToken"
      actions   = ["kms:Decrypt"]
      resources = [local.data.data_kms_key_arn]
    },
  ]

  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

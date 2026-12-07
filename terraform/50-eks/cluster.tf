locals {
  node_metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1 # pods cannot reach the node role
  }

  addons = {
    vpc-cni = {
      before_compute = true # nodes must start with network policy enforcement on
      configuration_values = jsonencode({
        enableNetworkPolicy = "true"
        env = {
          ENABLE_PREFIX_DELEGATION = "true" # more pods per node
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
    eks-pod-identity-agent = { before_compute = true }
    kube-proxy             = {}
    coredns                = {}
    metrics-server         = {} # needed by the HPAs
    # Disks for Prometheus and Loki.
    aws-ebs-csi-driver = {
      pod_identity_association = [{
        role_arn        = module.ebs_csi_identity.iam_role_arn
        service_account = "ebs-csi-controller-sa"
      }]
    }
  }
}

#trivy:ignore:AVD-AWS-0104 Nodes pull images and call AWS and external HTTPS APIs; pod egress is limited by NetworkPolicy.
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.30.2"

  name               = local.name
  kubernetes_version = var.kubernetes_version

  vpc_id     = local.network.vpc_id
  subnet_ids = local.network.app_subnet_ids

  # Private API only. People reach it through VPN or SSM. CI never talks to it:
  # Flux inside the cluster pulls releases from ECR.
  endpoint_public_access  = false
  endpoint_private_access = true
  deletion_protection     = true

  authentication_mode                      = "API" # access entries only, no aws-auth ConfigMap
  enable_cluster_creator_admin_permissions = false
  access_entries = {
    admin = {
      principal_arn = var.admin_role_arn
      policy_associations = {
        admin = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = { type = "cluster" }
        }
      }
    }
  }

  enable_irsa = false # workloads use EKS Pod Identity

  enabled_log_types                      = ["api", "audit", "authenticator"]
  cloudwatch_log_group_retention_in_days = var.log_retention_days

  # Kubernetes secrets are encrypted with a KMS key (module default).

  addons = { for k, v in local.addons : k => merge(v, {
    most_recent   = false
    addon_version = lookup(var.addon_versions, k, null)
  }) }

  # Two small fixed groups. App nodes come from Karpenter.
  eks_managed_node_groups = {
    # The platform itself: Flux, Karpenter, Envoy, Flagger, External Secrets.
    # Karpenter cannot run on nodes it manages.
    platform = {
      ami_type         = "BOTTLEROCKET_x86_64"
      instance_types   = ["m7i.large"]
      min_size         = 3 # one per AZ
      max_size         = 6
      desired_size     = 3
      labels           = { "cloudnova.dev/pool" = "platform" }
      metadata_options = local.node_metadata_options
    }
    # Prometheus and Loki. Own nodes, so a heavy query or a burst of logs cannot starve
    # Envoy or Flux, and an app problem cannot take down the tools that show it.
    # Not Karpenter: they keep data on EBS disks, and Karpenter would move them to save money.
    observability = {
      ami_type       = "BOTTLEROCKET_x86_64"
      instance_types = ["r7i.large"] # memory-heavy: 2 vCPU, 16 GiB
      min_size       = 3             # one per AZ, like the disks
      max_size       = 6
      desired_size   = 3
      labels         = { "cloudnova.dev/pool" = "observability" }
      taints = {
        observability = { key = "cloudnova.dev/observability", value = "true", effect = "NO_SCHEDULE" }
      }
      metadata_options = local.node_metadata_options
    }
  }

  # Exactly one SG carries this tag; Karpenter finds its node SG by it.
  node_security_group_tags = { "karpenter.sh/discovery" = local.name }
  node_security_group_additional_rules = {
    alb_to_envoy = {
      description              = "ALB to Envoy"
      from_port                = 8080
      to_port                  = 8080
      source_security_group_id = local.edge.alb_sg_id
    }
    alb_to_envoy_ready = {
      description              = "ALB health check to Envoy"
      from_port                = 19003
      to_port                  = 19003
      source_security_group_id = local.edge.alb_sg_id
    }
  }
}

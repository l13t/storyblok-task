# IAM and the spot interruption queue for Karpenter. The controller and its node
# pools are in k8s/infrastructure.
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "21.30.2"

  cluster_name                    = module.eks.cluster_name
  iam_role_name                   = "${local.name}-karpenter"
  iam_role_use_name_prefix        = false
  node_iam_role_name              = "${local.name}-karpenter-node"
  node_iam_role_use_name_prefix   = false
  create_pod_identity_association = true
  namespace                       = "kube-system"
  service_account                 = "karpenter"
}

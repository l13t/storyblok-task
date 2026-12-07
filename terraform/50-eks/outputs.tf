output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API endpoint (private)."
  value       = module.eks.cluster_endpoint
}

output "cluster_ca_data" {
  description = "Base64 cluster CA certificate."
  value       = module.eks.cluster_certificate_authority_data
}

output "karpenter_queue_name" {
  description = "SQS queue with spot interruption events."
  value       = module.karpenter.queue_name
}

output "karpenter_node_role_name" {
  description = "IAM role of the nodes Karpenter starts."
  value       = module.karpenter.node_iam_role_name
}

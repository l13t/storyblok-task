output "alb_arn_suffix" {
  description = "ALB ARN suffix (CloudWatch LoadBalancer dimension)."
  value       = module.alb.arn_suffix
}

output "alb_dns_name" {
  description = "ALB DNS name (target for the public DNS record)."
  value       = module.alb.dns_name
}

output "alb_sg_id" {
  description = "ALB security group ID. The EKS nodes accept Envoy traffic from it."
  value       = module.alb.security_group_id
}

output "envoy_target_group_arn" {
  description = "Target group that receives the Envoy pods."
  value       = module.alb.target_groups["envoy"].arn
}

output "envoy_target_group_arn_suffix" {
  description = "Envoy target group ARN suffix (CloudWatch TargetGroup dimension)."
  value       = module.alb.target_groups["envoy"].arn_suffix
}

output "api_hostname" {
  description = "Public hostname of the api."
  value       = var.api_hostname
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC."
  value       = module.vpc.vpc_cidr_block
}

output "azs" {
  description = "The three availability zones used by all subnet tiers, in subnet order."
  value       = local.azs
}

output "public_subnet_ids" {
  description = "Public subnet IDs (ALB, NAT), one per AZ."
  value       = module.vpc.public_subnets
}

output "app_subnet_ids" {
  description = "Private app subnet IDs (EKS nodes and pods), one per AZ."
  value       = module.vpc.private_subnets
}

output "data_subnet_ids" {
  description = "Private data subnet IDs (RDS, Redis), one per AZ."
  value       = module.vpc.database_subnets
}

output "app_subnet_cidrs" {
  description = "CIDR blocks of the app subnets."
  value       = module.vpc.private_subnets_cidr_blocks
}

output "data_subnet_cidrs" {
  description = "CIDR blocks of the data subnets."
  value       = module.vpc.database_subnets_cidr_blocks
}

output "vpc_endpoints_sg_id" {
  description = "Security group of the interface VPC endpoints."
  value       = module.vpc_endpoints_sg.id
}

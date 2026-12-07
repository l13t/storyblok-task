# Interface endpoints keep ECR pulls, log shipping and secret reads inside the
# VPC: no NAT data charge, and they keep working if NAT is degraded.
module "vpc_endpoints" {
  source  = "terraform-aws-modules/vpc/aws//modules/vpc-endpoints"
  version = "6.9.0"

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnets
  security_group_ids = [module.vpc_endpoints_sg.id]

  endpoints = merge(
    { for s in var.interface_endpoint_services : s => {
      service             = s
      private_dns_enabled = true
      tags                = { Name = "${local.name}-${s}" }
    } },
    {
      # Gateway endpoint: ECR stores image layers in S3, so this covers layer pulls for free.
      s3 = {
        service         = "s3"
        service_type    = "Gateway"
        route_table_ids = module.vpc.private_route_table_ids
        tags            = { Name = "${local.name}-s3" }
      }
    },
  )
}

# The endpoints' own SG. Pods reach them from the app subnets, so ingress
# is by subnet CIDR: 10-network stays independent of the node SGs.
module "vpc_endpoints_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = "${local.name}-vpc-endpoints"
  use_name_prefix = false
  description     = "Interface VPC endpoints. HTTPS from the app subnets only."
  vpc_id          = module.vpc.vpc_id

  ingress_rules = { for az, cidr in zipmap(local.azs, local.app_subnet_cidrs) : az => {
    description = "HTTPS from app subnet ${az}"
    from_port   = 443
    to_port     = 443
    cidr_ipv4   = cidr
  } }
}

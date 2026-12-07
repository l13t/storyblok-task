locals {
  name = "cloudnova-prod"
  azs  = var.azs

  # 10.20.0.0/24 .. 10.20.2.0/24
  public_subnet_cidrs = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, i)]
  # 10.20.16.0/20 .. 10.20.48.0/20 (big: every pod gets an IP)
  app_subnet_cidrs = [for i in range(3) : cidrsubnet(var.vpc_cidr, 4, i + 1)]
  # 10.20.200.0/24 .. 10.20.202.0/24
  data_subnet_cidrs = [for i in range(3) : cidrsubnet(var.vpc_cidr, 8, 200 + i)]
}

data "aws_caller_identity" "current" {}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = local.name
  cidr = var.vpc_cidr
  azs  = local.azs

  enable_dns_support   = true
  enable_dns_hostnames = true # required for interface endpoint private DNS

  # --- Public tier: ALB and NAT only. Nothing else should get a public IP.
  public_subnets          = local.public_subnet_cidrs
  public_subnet_tags      = { Tier = "public" }
  map_public_ip_on_launch = false

  # --- App tier (module "private"): EKS nodes and pods.
  private_subnets       = local.app_subnet_cidrs
  private_subnet_suffix = "app"
  # Karpenter finds its subnets by the discovery tag.
  private_subnet_tags = { Tier = "app", "karpenter.sh/discovery" = local.name }

  # One NAT per AZ: an AZ outage then only takes down that AZ's egress.
  # Cost trade-off: ~3x NAT hourly charge vs a single NAT. Endpoints (endpoints.tf)
  # keep most AWS API traffic (ECR pulls, logs, secrets) off NAT data processing.
  enable_nat_gateway     = true
  single_nat_gateway     = false
  one_nat_gateway_per_az = true

  # --- Data tier (module "database"): RDS and Redis.
  # Own route tables with the local VPC route only. No default route, so RDS/Redis
  # cannot reach the internet or be reached from it even if an SG is misconfigured.
  database_subnets                       = local.data_subnet_cidrs
  database_subnet_suffix                 = "data"
  database_subnet_tags                   = { Tier = "data" }
  create_database_subnet_group           = false # 20-data owns the RDS and Redis subnet groups
  create_database_subnet_route_table     = true
  create_database_nat_gateway_route      = false
  create_database_internet_gateway_route = false

  # Rules are in nacl_data.tf.
  database_dedicated_network_acl = true
  database_inbound_acl_rules     = local.data_inbound_acl_rules
  database_outbound_acl_rules    = local.data_outbound_acl_rules

  # Take over the default SG and strip all rules so nothing can use it by accident.
  manage_default_security_group = true
  default_security_group_name   = "${local.name}-default-do-not-use"

  # Not used by any subnet; leave the AWS defaults alone.
  manage_default_network_acl = false
  manage_default_route_table = false
}
